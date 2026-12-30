# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
"""Capture two test boots from a trusted, ordinary Anomalous disk image."""
import json
from pathlib import Path
import shutil
import subprocess
import sys
import time


def complete_lines(serial):
    # QEMU may still be writing the final line when we check or stop it.
    return [line.removesuffix(b"\r") for line in serial.read_bytes().split(b"\n")[:-1]]


def wait_for(guest, serial, event):
    deadline = time.monotonic() + 45
    while guest.poll() is None and time.monotonic() < deadline:
        if serial.exists():
            for line in complete_lines(serial):
                if line.startswith(b"{") and json.loads(line).get("event") == event:
                    return
        time.sleep(0.05)
    raise RuntimeError(f"Guest did not report {event}")


def capture(work, enabled):
    name = "network" if enabled else "no-device"
    serial = work / f"{name}.log"
    args = ["qemu-system-x86_64", "-machine", "q35", "-m", "256M",
            "-drive", "format=raw,file=guest.img,snapshot=on", "-no-reboot",
            "-no-shutdown", "-display", "none", "-serial", f"file:{name}.log",
            "-monitor", "stdio"]
    if enabled:
        args += ["-netdev", "user,id=isolated,restrict=on", "-device",
                 "virtio-net-pci,netdev=isolated,disable-legacy=on,disable-modern=off"]
    else:
        args += ["-nic", "none"]
    with subprocess.Popen(args, cwd=work, stdin=subprocess.PIPE, stdout=subprocess.DEVNULL) as guest:
        try:
            wait_for(guest, serial, "bootstrap_shell.ready")
            if enabled:
                for key in [*"firewall", "spc", *"show", "ret"]:
                    guest.stdin.write(f"sendkey {key} 50\n".encode())
                    guest.stdin.flush()
                    time.sleep(0.12)
                wait_for(guest, serial, "bootstrap_shell.command.completed")
        finally:
            if guest.poll() is None:
                guest.terminate()
                try:
                    guest.wait(timeout=4)
                except subprocess.TimeoutExpired:
                    guest.kill()

    expected = ["kernel.network_device"]
    if enabled:
        expected += ["kernel.network_device.address", "kernel.network_device.policy",
                     *["bootstrap_shell.firewall.rule"] * 4, "bootstrap_shell.firewall"]
    selected = []
    positions = []
    events = []
    for index, line in enumerate(complete_lines(serial)):
        if not line.startswith(b"{"):
            continue
        record = json.loads(line)
        if record.get("event") in expected:
            events.append(record["event"])
            selected.append(line)
            positions.append(index)
    if events != expected:
        raise RuntimeError(f"Unexpected {name} event sequence {events!r}")
    if enabled and (positions[4] != positions[2] + 2 or positions[7] != positions[5] + 2):
        raise RuntimeError("Interleaved firewall report")
    (work / f"{name}.jsonl").write_bytes(b"\n".join(selected) + b"\n")
    print(f"Captured {len(selected)} records from the {name} boot")


if __name__ == "__main__":
    directory = Path(sys.argv[2])
    shutil.copyfile(sys.argv[1], directory / "guest.img")
    capture(directory, True)
    capture(directory, False)
