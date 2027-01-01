# Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
"""Drive only the named GTK dialogs on the server created by linux.sh."""
import os
from pathlib import Path
import re
import subprocess
import sys
import time


def require_disposable_display():
    display = os.environ.get("DISPLAY", "")
    match = re.fullmatch(r":([0-9]+)", display)
    auth = Path.cwd() / "display.auth"
    if not match or os.environ.get("XAUTHORITY") != str(auth) or not auth.is_file():
        raise SystemExit("Run linux.sh to create the test display and authority file")
    pid = int(Path(f"/tmp/.X{match[1]}-lock").read_text())
    server = Path(f"/proc/{pid}")
    args = (server / "cmdline").read_bytes().split(b"\0")
    if ((server / "comm").read_text().strip() != "Xvfb" or display.encode() not in args
            or b"-auth" not in args or args[args.index(b"-auth") + 1] != os.fsencode(auth)):
        raise SystemExit("Refusing input outside the isolated Xvfb server")


def xdo(*args):
    return subprocess.check_output(["xdotool", *args], text=True, timeout=5).strip()


def focus(app, title):
    deadline = time.monotonic() + 30
    while time.monotonic() < deadline:
        if app.poll() is not None:
            raise RuntimeError(f"Picker exited before {title} with status {app.returncode}")
        try:
            found = xdo("search", "--onlyvisible", "--all", "--pid", str(app.pid), "--name", f"^{title}$")
        except subprocess.CalledProcessError as exc:
            if exc.returncode != 1:
                raise
            time.sleep(0.05)
            continue
        if not found.isdecimal():
            raise RuntimeError(f"Expected one {title} dialog")
        parent = xdo("search", "--onlyvisible", "--all", "--pid", str(app.pid),
                     "--name", "^Dimension folder test$")
        transient = subprocess.check_output(
            ["xprop", "-id", found, "WM_TRANSIENT_FOR"], text=True, timeout=5)
        target = re.search(r"0x[0-9a-fA-F]+", transient)
        if not parent.isdecimal() or not target or int(target.group(), 16) != int(parent):
            raise RuntimeError("Folder picker is not attached to the host window")
        xdo("windowfocus", "--sync", found)
        return found
    raise TimeoutError(f"No {title} dialog")


def send(window, *keys):
    if xdo("getwindowfocus") != window:
        raise RuntimeError("Picker lost focus")
    xdo(*keys)


def run():
    require_disposable_display()
    folder = Path.home() / "Notes with spaces — café"
    folder.mkdir(mode=0o700)
    app = subprocess.Popen([*sys.argv[1:], str(folder)], stdout=subprocess.PIPE, text=True)
    try:
        cancel = focus(app, "Dimension cancel folder")
        send(cancel, "key", "--clearmodifiers", "Escape")
        for title in ("Dimension select folder", "Dimension late folder"):
            select = focus(app, title)
            if title == "Dimension late folder":
                # Reopen a populated notebook after first selecting it empty.
                (folder / "notebook.ny").write_bytes(b"one file")
            # GTK can append the sole child to a pasted directory name.
            # Finish with a temporary nonmatching character, then remove
            # that character and submit the exact directory name.
            subprocess.run(["xsel", "--clipboard", "--input"], input=str(folder) + "!",
                           text=True, check=True, timeout=5)
            send(select, "key", "--clearmodifiers", "--delay", "100", "ctrl+l", "ctrl+a", "ctrl+v")
            time.sleep(0.5)
            send(select, "key", "--clearmodifiers", "--delay", "15", "BackSpace", "Return")
        output, _ = app.communicate(timeout=30)
        if app.returncode or output != "Mounted WebView and GTK folder checks passed\n":
            raise RuntimeError(f"Folder client exited with {app.returncode}, output {output!r}")
        print(output, end="")
    finally:
        if app.poll() is None:
            app.terminate()
            try:
                app.wait(timeout=5)
            except subprocess.TimeoutExpired:
                app.kill()
                app.wait()


if __name__ == "__main__":
    run()
