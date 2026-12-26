# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
"""Exercise Ny approvals against two disposable, headless Fission sessions."""

from contextlib import contextmanager
import json
import os
from pathlib import Path
import secrets
import select
import shutil
import signal
import subprocess
import sys
import tempfile


KIT = Path(__file__).resolve().parents[2]
FISSION = Path(os.getenv("FISSION_ROOT", KIT.parent / "exec-anomalous-reliquary-fission")).resolve()
SDK = Path(os.getenv("NIL_SDK", KIT / ".execute/toolchain/nil-sdk/bin")).resolve()
SESSIONS = (
    (("start", "running"), ("status", "running"), ("pause", "paused"), ("status", "paused"),
     ("resume", "running"), ("status", "running"), ("shutdown", "stopped")),
    (("start", "running"), ("status", "running"), ("shutdown", "stopped")),
)


def prepare(work, env, image):
    # Only execute code from a trusted development checkout. Leave its build
    # directory and any existing guest media entirely outside this test.
    if not (FISSION / "fission").is_file():
        raise SystemExit("Set FISSION_ROOT to a trusted Fission development checkout.")
    for name in ("fission", "nil.project.nildata", "code/fission.nildata", "tests/guest.s"):
        (work / name).parent.mkdir(exist_ok=True)
        shutil.copy(FISSION / name, work / name)
    for pattern in ("code/*.ny", "code/*.py"):
        for path in FISSION.glob(pattern):
            shutil.copyfile(path, work / "code" / path.name)

    def build(*command):
        subprocess.run(command, cwd=work, env=env, check=True, timeout=90,
                       stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL)

    if image is None:
        build("as", "--32", "tests/guest.s", "-o", "guest.o")
        build("ld", "-m", "elf_i386", "-Ttext", "0x7c00", "--oformat", "binary",
              "-o", "guest.img", "guest.o")
        with (work / "guest.img").open("ab") as disk:
            disk.truncate(1024 * 1024)
    else:
        # A trusted build artifact supplied by the test operator. This path
        # never enters an application declaration or a guest request.
        if not image.is_file() or image.stat().st_size != 16 * 1024 * 1024:
            raise SystemExit("Expected the 16 MiB raw Anomalous boot image from make image.")
        shutil.copyfile(image, work / "guest.img")
    build(KIT / "dimension", "build", KIT / "code/tests/fission_live.ny",
          work / "host.nil", "anomalous.admission")


@contextmanager
def child(command, work, env):
    # Fission owns and reaps its QEMU child, including on SIGTERM. Give its
    # cleanup a deadline even on a protocol error or an interrupted test.
    with subprocess.Popen(command, cwd=work, env=env, start_new_session=True, bufsize=0,
                          stdin=subprocess.PIPE, stdout=subprocess.PIPE) as process:
        try:
            yield process
            if process.wait(timeout=5) != 0 or process.stdout.read(1):
                raise RuntimeError(f"{command[0]} failed or emitted extra output")
        finally:
            if process.poll() is None:
                process.terminate()
                try:
                    process.wait(timeout=6)
                except subprocess.TimeoutExpired:
                    process.kill()
                    process.wait()


def timeout(signum, frame):
    raise TimeoutError("Timed out waiting for the Ny host or Fission")


def line(process, seconds=15):
    # Bound incomplete lines too. A peer could stall after writing one byte.
    signal.alarm(seconds)
    try:
        data = process.stdout.readline(4096)
    finally:
        signal.alarm(0)
    if not data.endswith(b"\n"):
        raise RuntimeError(f"Missing or oversized line from {process.args[0]}")
    return data


def expect(host, action):
    if line(host) != (action + "\n").encode():
        raise RuntimeError(f"Expected Ny approval for {action}")


def observe(guest, event, seconds=15, **fields):
    row = json.loads(line(guest, seconds))
    if row.get("event") != event or any(row.get(k) != v for k, v in fields.items()):
        raise RuntimeError(f"Expected {event} {fields}, observed {row}")
    return row


def run(work, image):
    scratch = work / "tmp"
    scratch.mkdir()
    env = {"PATH": os.defpath, "HOME": str(work), "TMPDIR": str(scratch), "NIL_SDK": str(SDK)}
    prepare(work, env, image)
    ready = "boot.ready" if image is not None else "fixture.written"
    disk = work / "guest.img"
    original = disk.read_bytes()
    policy = [SDK / "nilinterpreter", "--no-ai", "--strict-bounds", work / "host.nil", "--",
              work / "code/fission.nildata"]
    launcher = [work / "fission", "--json", "run", disk, "--accel", "tcg",
                "--expect-event", ready]
    traces = []
    with child(policy, work, env) as host:
        for session in SESSIONS:
            # The private host allocates a new opaque generation before
            # placing a child in the same slot. No application supplies it.
            host.stdin.write(secrets.token_hex(16).encode("ascii") + b"\n")
            expect(host, "start")
            states = []
            with child(launcher, work, env) as guest:
                observe(guest, "plan", seconds=100, media="raw", accelerator="tcg")
                for action, expected in session:
                    if action != "start":
                        expect(host, action)
                        guest.stdin.write((action + "\n").encode())
                    state = observe(guest, action, state=expected)["state"]
                    if action == "start":
                        observe(guest, "serial", seconds=20, observed=ready)
                    if select.select([host.stdout], [], [], 0)[0]:
                        raise RuntimeError("Ny must wait for each observation before continuing")
                    host.stdin.write((state + "\n").encode())
                    states.append(state)
            if disk.read_bytes() != original or any(scratch.iterdir()):
                raise RuntimeError("Fission changed the input disk or left temporary files")
            traces.append(" ".join(states))
    return ready + " in both guests. States " + " / ".join(traces)


if __name__ == "__main__":
    signal.signal(signal.SIGALRM, timeout)
    signal.signal(signal.SIGTERM, signal.default_int_handler)
    signal.signal(signal.SIGHUP, signal.default_int_handler)
    if len(sys.argv) > 2:
        raise SystemExit("Usage: fission_live.py [ANOMALOUS_IMAGE]")
    image = Path(sys.argv[1]).resolve(strict=True) if len(sys.argv) == 2 else None
    with tempfile.TemporaryDirectory(prefix="dimension-fission-") as directory:
        observed = run(Path(directory), image)
    print(f"Fission observed {observed}. Both guests exited, disk unchanged, scratch removed.")
