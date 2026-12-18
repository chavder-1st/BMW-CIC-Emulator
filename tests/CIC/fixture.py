"""Exercise the CIC client against an in-memory peer on a private loopback port."""

import json
import os
import subprocess
import sys
import threading
from http.server import BaseHTTPRequestHandler, HTTPServer


ENVS = [
    {"id": "f30", "kind": "cic", "build": {"state": "ready"}},
    {"id": "other", "kind": "mgu7", "build": {"state": "ready"}},
    {"id": "unfinished", "kind": "cic", "build": {"state": "building"}},
]
FRAME = b"\x00\x7f\xff" * (1280 * 480)


class Fixture(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def reply(self, body=b"", status=200, headers=None):
        self.send_response(status)
        for key, value in (headers or {}).items():
            self.send_header(key, str(value))
        self.end_headers()
        try:
            self.wfile.write(body)
        except (BrokenPipeError, ConnectionResetError):
            pass  # The client closes early when a size limit is reached.

    def send_json(self, payload):
        self.reply(json.dumps(payload).encode(), headers={"Content-Type": "application/json"})

    def do_GET(self):
        peer = self.server
        if self.path == "/api/state":
            self.send_json({"envs": ENVS, "running": peer.running})
        elif self.path == "/api/run/status":
            self.send_json({"kind": "cic", "env": peer.running, "disp": [1280, 480],
                            "state": "running" if peer.ready else "booting",
                            "boot_pct": 100 if peer.ready else 30})
        elif self.path.startswith("/api/run/frame?since="):
            since = int(self.path.split("=")[1])
            if since == 7:
                return self.reply(status=204)
            peer.ready = True
            data = FRAME
            if since == 8:
                data = b"short"
            elif since == 11:
                data += b"x"
            self.reply(data, headers={"X-Frame-Seq": 10 if since == 10 else 7,
                                      "X-Frame-W": 640 if since == 9 else 1280,
                                      "x-FRAME-h": 480, "X-Frame-Fmt": "rgb"})
        elif self.path == "/api/redirect":
            self.reply(status=302, headers={"Location": "/api/state"})
        elif self.path == "/api/oversize":
            self.reply(b"x" * (1024 * 1024 + 1))
        elif self.path == "/api/headers":
            self.reply(headers={"X-Large": "x" * (16 * 1024)})
        else:
            self.reply(status=404)

    def do_POST(self):
        peer = self.server
        payload = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        peer.posts.append((self.path, payload))
        if self.headers.get_content_type() != "application/json":
            return self.reply(status=415)
        if self.path == "/api/env/f30/start":
            if payload.get("cold") is not False:
                return self.reply(status=400)
            peer.running = "f30"
        elif self.path == "/api/input/key" and payload == {"code": 1, "val": 1}:
            peer.running = "another-cic"
        self.send_json({"ok": True})


def main(executable):
    with HTTPServer(("127.0.0.1", 0), Fixture) as server:
        server.running, server.ready, server.posts = None, False, []
        thread = threading.Thread(target=server.serve_forever, args=(0.02,))
        thread.start()
        try:
            # A stale proxy configuration must never intercept local traffic.
            env = dict(os.environ, http_proxy="http://127.0.0.1:1", no_proxy="", NO_PROXY="")
            subprocess.run([executable, str(server.server_port)], env=env, check=True, timeout=15)
        finally:
            server.shutdown()
            thread.join()
        expected = [
            ("/api/env/f30/start", {"cold": False}),
            ("/api/input/key", {"code": 8, "val": 1}),
            ("/api/input/key", {"code": 8, "val": 0}),
            ("/api/input/tilt", {"dir": "left"}),
            ("/api/input/rotor", {"delta": -1}),
            ("/api/input/rotor", {"delta": 1}),
            ("/api/input/key", {"code": 1, "val": 1}),
        ]
        if server.posts != expected:
            raise AssertionError(f"Unexpected CIC requests: {server.posts}")
        print("CIC client tests passed.")


if __name__ == "__main__":
    main(sys.argv[1])
