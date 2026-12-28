# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
"""Run one browser client against private HTTP and HTTPS fixtures."""
from contextlib import contextmanager
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import os
from pathlib import Path
import ssl
import subprocess
import sys
import tempfile
import threading


class Page(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def do_GET(self):
        self.server.visits.append(self.path)
        body = b'<!doctype html><meta charset=utf-8><title>Photon</title><a href="/page-request">Link</a>'
        if self.path == "/redirect":
            self.send_response(302)
            self.send_header("Location", self.server.origin + "/follow")
        else:
            self.send_response(200)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        try:
            self.wfile.write(body)
        except (BrokenPipeError, ConnectionResetError):
            # WebKit may cancel before reading a redirect response body.
            pass


class Server(ThreadingHTTPServer):
    def get_request(self):
        peer, addr = super().get_request()
        peer.settimeout(4)
        if self.tls:
            try:
                peer = self.tls.wrap_socket(peer, server_side=True)
            except OSError:
                peer.close()
                raise
        return peer, addr


@contextmanager
def running(tls=None):
    with Server(("127.0.0.1", 0), Page) as server:
        server.tls = tls
        server.visits = []
        scheme = "https" if tls else "http"
        server.origin = f"{scheme}://127.0.0.1:{server.server_port}"
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            yield server
        finally:
            server.shutdown()
            thread.join()


def run_trusted(command, env):
    """Give the test client a private CA bundle in its own mount namespace."""
    bundle = Path("/etc/ssl/certs/ca-certificates.crt")
    original = bundle.read_bytes()
    # WebKit's nested sandbox creates Unix sockets below the runtime path.
    # A long checkout or TMPDIR can exceed the socket pathname limit.
    with tempfile.TemporaryDirectory(dir="/tmp", prefix="dak.") as scratch:
        root = Path(scratch)
        profile = root / "profile"
        profile.mkdir(mode=0o700)

        def openssl(*args):
            subprocess.run(["openssl", *args], cwd=root, check=True, timeout=30,
                           stdout=subprocess.DEVNULL, stderr=subprocess.PIPE)

        openssl("req", "-x509", "-newkey", "rsa:2048", "-nodes", "-days", "1",
                "-subj", "/CN=Temporary Dimension test CA",
                "-addext", "basicConstraints=critical,CA:TRUE",
                "-addext", "keyUsage=critical,keyCertSign", "-keyout", "root.key", "-out", "root.pem")
        openssl("req", "-new", "-newkey", "rsa:2048", "-nodes", "-subj", "/CN=127.0.0.1",
                "-keyout", "leaf.key", "-out", "leaf.csr")
        (root / "leaf.ext").write_text("basicConstraints=critical,CA:FALSE\n"
                                       "extendedKeyUsage=serverAuth\nsubjectAltName=IP:127.0.0.1\n")
        openssl("x509", "-req", "-in", "leaf.csr", "-CA", "root.pem", "-CAkey", "root.key",
                "-CAcreateserial", "-days", "1", "-extfile", "leaf.ext", "-out", "leaf.pem")
        trusted = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        trusted.load_cert_chain(root / "leaf.pem", root / "leaf.key")
        (root / "root.key").unlink()
        (root / "leaf.key").unlink()
        # Restrict the temporary bundle to the client. The host stays read-only
        # and the browser keeps its own sandbox and normal TLS verification.
        isolated = ["bwrap", "--die-with-parent", "--ro-bind", "/", "/", "--dev", "/dev",
                    "--proc", "/proc", "--tmpfs", "/dev/shm", "--bind", profile, profile,
                    "--ro-bind", root / "root.pem", bundle, "--"]
        private = dict(env, HOME=str(profile), TMPDIR=str(profile), XDG_RUNTIME_DIR=str(profile))
        with running(trusted) as server:
            subprocess.run([*isolated, *command, server.origin], env=private, check=True, timeout=120)
        if [p for p in server.visits if p != "/favicon.ico"] != ["/trusted?mode=read"]:
            raise RuntimeError(f"Unexpected trusted HTTPS requests {server.visits!r}")
    if bundle.read_bytes() != original:
        raise RuntimeError("The system CA bundle changed during the test")
    print("Verified one trusted HTTPS request in a private profile. System CA bundle unchanged.")


def main(command):
    hello = threading.Event()
    context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    context.set_servername_callback(lambda *_: hello.set())
    with tempfile.TemporaryDirectory() as private:
        cert, key = Path(private) / "cert.pem", Path(private) / "key.pem"
        # No trust store is changed. The browser must refuse this certificate.
        subprocess.run(["openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes",
                        "-days", "1", "-subj", "/CN=127.0.0.1", "-addext", "subjectAltName=IP:127.0.0.1",
                        "-keyout", key, "-out", cert], check=True, stderr=subprocess.DEVNULL, timeout=30)
        context.load_cert_chain(cert, key)
    with running() as http, running(context) as https:
        env = dict(os.environ, NO_PROXY="127.0.0.1", no_proxy="127.0.0.1")
        client = [*command, str(http.server_port), https.origin]
        mode = env.get("DIMENSION_HTML_HTTPS", "0")
        if mode == "1":
            run_trusted(client, env)
        elif mode == "0":
            subprocess.run(client, check=True, timeout=120, env=env)
        else:
            raise ValueError("DIMENSION_HTML_HTTPS must be 0 or 1")
    # /local is a host-issued load between redirect cancellation and approval.
    # A request before approval, an extra follow or a page-driven load fails.
    visits = [p for p in http.visits if p != "/favicon.ico"]
    if visits != ["/Start?q=A%20B", "/redirect", "/local", "/follow", "/embedded"]:
        raise RuntimeError(f"Unexpected HTTP requests {visits!r}")
    if not hello.is_set() or https.visits:
        raise RuntimeError("Expected a TLS handshake and no request to the untrusted HTTPS origin")
    print("HTTP request order verified. Untrusted TLS refused before any HTTPS document request.")


if __name__ == "__main__":
    main(sys.argv[1:])
