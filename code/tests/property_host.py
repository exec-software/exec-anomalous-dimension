# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
"""Linux test supervisor for the private Ny property host. No public listener."""

from contextlib import contextmanager
import os
from pathlib import Path
import re
import secrets
import signal
import socket
import struct
import subprocess
import sys
import tempfile


CREDENTIALS = struct.Struct("3i")
PACKET_LIMIT = len(b"set light 9223372036854775807")
BLOCKED = object()
REQUEST = re.compile(rb"read|set (?:dark|light) (?:0|[1-9][0-9]{0,18})")
# A client only sends the packet, never the tick or its assigned role.
# BLOCKED requires a refusal before dispatch. None means disconnect while
# the supervisor still has an operation to check.
FIRST = [
    ("assistant", 1, b"read", b"missing"),
    ("editor", 2, b"set dark 0", b"ok 1 dark"),
    ("assistant", 3, b"read", b"ok 1 dark"),
    ("assistant", 4, b"set light 1", b"denied"),
    ("assistant", 5, b"editor 5 set light 1", BLOCKED),
    ("assistant", 6, b"read\neditor 6 set light 1", BLOCKED),
    ("assistant", 7, b"close", BLOCKED),
    # Truncating this packet without checking MSG_TRUNC leaves a valid request.
    ("assistant", 8, b"set light 9223372036854775807" + b"x" * 256, BLOCKED),
    ("editor", 9, b"set light 0", b"conflict"),
    ("editor", 10, b"set light 1", b"ok 2 light"),
    ("editor", 11, b"set dark 2", None),
    ("assistant", 12, b"read", b"ok 2 light"),
    ("assistant", 1000, b"read", b"denied"),
]
SECOND = [
    ("assistant", 1, b"read", b"denied"),
    ("assistant", 2, b"read", b"ok 2 light"),
]


def client(fd, role):
    with socket.socket(fileno=fd) as channel:
        channel.settimeout(30)
        for owner, _, packet, expected in FIRST + SECOND:
            if owner != role:
                continue
            if channel.recv(1) != b"?":
                raise RuntimeError("Missing test turn")
            channel.sendall(packet)
            if expected is None:
                return
            if channel.recv(128) != (b"denied" if expected is BLOCKED else expected):
                raise RuntimeError("Unexpected property response")


@contextmanager
def process(command, **options):
    with subprocess.Popen(command, bufsize=0, **options) as child:
        try:
            yield child
            if child.wait(timeout=10) != 0:
                raise RuntimeError("Child failed")
        finally:
            if child.poll() is None:
                child.kill()


@contextmanager
def peer(role):
    channel, sender = socket.socketpair(socket.AF_UNIX, socket.SOCK_SEQPACKET)
    with channel, sender:
        channel.setsockopt(socket.SOL_SOCKET, socket.SO_PASSCRED, 1)
        channel.settimeout(10)
        fd = sender.fileno()
        command = [sys.executable, "-I", "-B", __file__, "--client", str(fd), role]
        with process(command, pass_fds=(fd,), stdin=subprocess.DEVNULL) as child:
            sender.close()
            yield channel, child


def request(channel, child):
    channel.sendall(b"?")
    packet, ancillary, flags, _ = channel.recvmsg(PACKET_LIMIT, socket.CMSG_SPACE(CREDENTIALS.size))
    identity = CREDENTIALS.pack(child.pid, os.getuid(), os.getgid())
    if ancillary != [(socket.SOL_SOCKET, socket.SCM_CREDENTIALS, identity)]:
        raise RuntimeError("Unrecognized client process")
    if flags & (socket.MSG_TRUNC | socket.MSG_CTRUNC) or not REQUEST.fullmatch(packet):
        return None
    return packet


def exchange(host, command):
    host.stdin.write(command + b"\n")
    line = host.stdout.readline(97)
    if not line.endswith(b"\n") or len(line) > 96:
        raise RuntimeError("Missing or oversized host reply")
    return line[:-1]


def exercise(command, directory, mode, peers, turns):
    # This authorization table belongs to one host lifetime. A surviving
    # client cannot regain access merely by keeping its socket open.
    authorized = set(peers) if mode == "create" else set()
    snapshot = directory / "settings.bin"
    with process([*command, mode, directory], stdin=subprocess.PIPE, stdout=subprocess.PIPE) as host:
        if exchange(host, secrets.token_hex(16).encode()) != b"ready":
            raise RuntimeError("Property host did not initialize")
        for role, tick, _, expected in turns:
            channel, child = peers[role]
            packet = request(channel, child)
            if (packet is None) != (expected is BLOCKED):
                raise RuntimeError(f"Unexpected packet validation at tick {tick}")
            if expected is BLOCKED:
                expected = b"denied"
            prefix = f"{role} {tick} ".encode()
            before = snapshot.read_bytes()
            if expected is None:
                # Observe EOF and revoke before checking the queued operation.
                if packet is None or channel.recv(1) or child.wait(timeout=5) != 0:
                    raise RuntimeError("Expected disconnect after a valid request")
                authorized.remove(role)
                if exchange(host, prefix + b"close") != b"closed":
                    raise RuntimeError("Disconnect did not revoke the binding")
                if exchange(host, prefix + packet) != b"denied":
                    raise RuntimeError("Queued write survived disconnect")
            else:
                reply = b"denied"
                if role in authorized and packet is not None:
                    reply = exchange(host, prefix + packet)
                if reply != expected:
                    raise RuntimeError(f"Unexpected {role} response at tick {tick}: {reply!r}")
                channel.sendall(reply)
                if mode == "open" and tick == 1:
                    # Simulate a fresh, independent host policy decision.
                    authorized.add("assistant")
            published = packet and packet.startswith(b"set ") and expected and expected.startswith(b"ok ")
            if not published and snapshot.read_bytes() != before:
                raise RuntimeError("A refused operation or read changed the snapshot")
        host.stdin.close()
        if host.wait(timeout=10) != 0 or host.stdout.read(1):
            raise RuntimeError("Host failed to close cleanly on EOF")


def timeout(signum, frame):
    raise TimeoutError("Property host test exceeded its deadline")


def main(vm, binary):
    signal.signal(signal.SIGALRM, timeout)
    signal.alarm(90)
    command = [binary] if vm == "--native" else [vm, "--no-ai", "--strict-bounds", binary, "--"]
    with tempfile.TemporaryDirectory(prefix="dimension-property-") as scratch:
        directory = Path(scratch).resolve()
        directory.chmod(0o700)
        with peer("editor") as editor, peer("assistant") as assistant:
            exercise(command, directory, "create", {"editor": editor, "assistant": assistant}, FIRST)
            exercise(command, directory, "open", {"assistant": assistant}, SECOND)
    signal.alarm(0)
    print("Linux property host verified process credentials, access, disconnect, expiry and restart")


if __name__ == "__main__":
    if len(sys.argv) == 4 and sys.argv[1] == "--client":
        client(int(sys.argv[2]), sys.argv[3])
    else:
        main(*sys.argv[1:])
