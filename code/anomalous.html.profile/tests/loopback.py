# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
"""Keep one test origin alive while independent processes reopen two profiles."""
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import threading


class Page(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def do_GET(self):
        if self.path != "/favicon.ico":
            self.server.visits.append(self.path)
        body = b'<!doctype html><title>Private profile check</title><a href="/unapproved">Request</a>'
        self.send_response(200 if self.path == "/profile" else 404)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(body)


def run(provider, command):
    # The home, caches and HTTP origin stay constant. Only the profile
    # changes, so a provider silently falling back to default storage fails.
    with tempfile.TemporaryDirectory(dir="/tmp", prefix="dak-profile.") as tmp:
        root = Path(tmp)
        env = dict(os.environ, HOME=tmp, TMPDIR=tmp, NO_PROXY="127.0.0.1", no_proxy="127.0.0.1")
        # A relative Wayland socket belongs to the parent runtime directory.
        if env.get("WAYLAND_DISPLAY") and not os.path.isabs(env["WAYLAND_DISPLAY"]) and env.get("XDG_RUNTIME_DIR"):
            env["WAYLAND_DISPLAY"] = os.path.join(env["XDG_RUNTIME_DIR"], env["WAYLAND_DISPLAY"])
        for name in ("XDG_CONFIG_HOME", "XDG_CACHE_HOME", "XDG_DATA_HOME", "XDG_STATE_HOME", "XDG_RUNTIME_DIR"):
            path = root / name
            path.mkdir(mode=0o700)
            env[name] = str(path)
        for label in ("a", "b"):
            (root / label).mkdir(mode=0o700)
        with ThreadingHTTPServer(("127.0.0.1", 0), Page) as server:
            server.visits = []
            thread = threading.Thread(target=server.serve_forever, daemon=True)
            thread.start()
            try:
                for step in ("seed-a", "seed-b", "read-a", "read-b"):
                    args = [*command, provider, root / step[-1], str(server.server_port), step]
                    result = subprocess.run(args, cwd=root, env=env, check=True, timeout=90,
                                            stdout=subprocess.PIPE, text=True)
                    if f"Profile step passed {step}" not in result.stdout.splitlines():
                        raise RuntimeError(f"Incomplete profile test for {step}")
            finally:
                server.shutdown()
                thread.join()
        if any((root / label / "missing").exists() for label in ("a", "b")):
            raise RuntimeError("Mount created a missing profile")
        if server.visits != ["/profile"] * 4:
            raise RuntimeError(f"Unexpected profile requests {server.visits!r}")
        print(f"{Path(command[0]).name} restored two isolated profiles across process restarts")


if __name__ == "__main__":
    run(sys.argv[1], sys.argv[2:])
