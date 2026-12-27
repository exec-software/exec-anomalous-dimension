# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
"""Run one browser client against private HTTP and untrusted HTTPS fixtures."""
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
        subprocess.run([*command, str(http.server_port), https.origin], check=True, timeout=120, env=env)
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
