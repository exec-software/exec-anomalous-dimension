# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
"""Compare Dimension shortcut decisions with the native Uniscreen guest."""
from hashlib import sha256
from pathlib import Path
import runpy
import sys


def menu(vm, name):
    # Compare the entire inlay, excluding the desk's changing event count.
    pixels = vm.screen(name, smoke["sheet"], (252, 212, accent), (252, 251, accent))
    return b"".join(pixels[(y * 1024 + 224) * 3:(y * 1024 + 800) * 3] for y in range(110, 684))


def compare(vm, controls):
    slot, original, taken, remap = controls.split()
    if not (0 <= int(slot) < 9 and all(len(k) == 1 and "a" <= k <= "z" for k in (original, taken, remap))):
        raise ValueError("Unexpected shortcut plan")
    vm.frame()
    first = vm.screen("desktop", (379, 45, accent), (62, 195, accent))
    vm.key(original)
    expected = menu(vm, "reactor")
    vm.key("esc")
    vm.key("ctrl", "k", frames=2)
    for key in "reactor":
        vm.key(key)
    vm.screen("search", smoke["sheet"], (252, 251, accent), (382, 202, accent))
    vm.key("ret")
    if menu(vm, "from-search") != expected:
        raise RuntimeError("Search opened a different menu")
    vm.key("esc")
    vm.key(taken)
    vm.key("down")
    vm.key("ret")
    for _ in range(int(slot)):
        vm.key("down")
    vm.key("ret")
    vm.key(taken)
    vm.screen("shortcut-conflict", smoke["sheet"], (252, 212 + int(slot) * 42, accent), (255, 655, accent))
    vm.key(remap)
    vm.key("esc")
    vm.key(original)
    vm.screen("old-shortcut", (62, 195, accent), (512, 384, 0xEEEAE2))
    vm.key(remap)
    if menu(vm, "from-remap") != expected:
        raise RuntimeError("Remapped shortcut opened a different menu")
    vm.key("esc")
    vm.key("q", frames=0)
    vm.wait('"reason":"task_exit"')
    vm.wait('"resources_restored":true')
    vm.wait("bootstrap_shell.prompt")
    for key in "desktop":
        vm.key(key, frames=0)
    vm.key("ret")
    vm.wait('"kind":"desktop","status":"ok"')
    if vm.screen("restarted", (379, 45, accent), (62, 195, accent)) != first:
        raise RuntimeError("Relaunch did not restore the first frame")
    vm.key(original)
    if menu(vm, "from-restart") != expected:
        raise RuntimeError("Relaunch did not restore the default shortcut")
    print("Matching Reactor menu RGB bytes", sha256(expected).hexdigest())


if __name__ == "__main__":
    root = Path(sys.argv[1]).resolve()
    smoke = runpy.run_path(str(root / "scripts/uniscreen-smoke.py"))
    accent = smoke["accent"]
    with smoke["boot"](root / "build/uniscreen-dev.img") as machine:
        compare(machine, Path(sys.argv[2]).read_text())
    print("Dimension and the Uniscreen guest agreed on Reactor search, shortcut conflict, remap and reset")
