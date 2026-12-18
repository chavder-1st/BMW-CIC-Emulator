"""A synthetic, ephemeral IDEmu peer. Barriers avoid timing-based test assertions."""
import json
import socket
import subprocess
import sys
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer


def guest(name, kind="cic"):
    return {"id": name, "kind": kind, "build": {"state": "ready"}}


class Peer(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def reply(self, body=b"", status=200, **headers):
        if not isinstance(body, bytes):
            body = json.dumps(body).encode()
            headers["Content-Type"] = "application/json"
        self.send_response(status)
        for key, value in headers.items():
            self.send_header(key, str(value))
        self.end_headers()
        self.wfile.write(body)

    def test_action(self, action):
        s = self.server
        if action in ("busy", "idle"):
            s.envs = [guest("one"), guest("other", "mgu"), guest("cic")]
            s.running = "other" if action == "busy" else None
        elif action == "running":
            s.booting = False
        elif action == "video":
            s.seq = 17
        elif action == "release":
            s.seq = 18
            s.release.set()
        elif action == "swap":
            s.running = "one"
        elif action == "broken":
            s.running = "cic"
            s.seq = 19
        elif action == "splash":
            s.booting = True
            s.seq = 20
        elif action in s.blocked:
            if not s.blocked[action].wait(2):
                return self.reply(status=408)
        else:
            return self.reply(status=404)
        self.reply({"ok": True})

    def do_GET(self):
        s = self.server
        if self.path.startswith("/api/test/"):
            return self.test_action(self.path.split("/")[-1])
        if self.path == "/api/state":
            return self.reply({"running": s.running, "envs": s.envs})
        if self.path == "/api/run/status":
            return self.reply({"kind": "cic", "env": s.running, "disp": [1280, 480],
                               "state": "booting" if s.booting else "running",
                               "boot_pct": 30 if s.booting else 100})
        if self.path.startswith("/api/run/frame?since="):
            since = int(self.path.split("=")[1])
            seq = s.seq
            if seq == 17 and since == 17:
                s.blocked["poll-held"].set()
                # A stale failure must not clobber the new connection.
                s.release.wait(3)
                return self.reply(status=503)
            if seq == since:
                return self.reply(status=204)
            frame = b"short" if seq == 19 else b"\x00\x7f\xff" * (1280 * 480)
            return self.reply(frame, **{"X-Frame-Seq": seq, "X-Frame-W": 1280,
                                        "X-Frame-H": 480, "X-Frame-Fmt": "rgb"})
        self.reply(status=404)

    def do_POST(self):
        s = self.server
        data = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        s.posts.append((self.path, data))
        if self.path == "/api/env/cic/start" and s.running is None:
            s.running = "cic"
            return self.reply({"ok": True})
        if self.path == "/api/input/rotor":
            s.blocked["input-held"].set()
            s.release.wait(3)
            return self.reply(status=503)
        self.reply(status=400)


def main(executable):
    with ThreadingHTTPServer(("127.0.0.1", 0), Peer) as server, socket.socket() as offline:
        offline.bind(("127.0.0.1", 0))
        server.running, server.envs, server.posts = None, [], []
        server.booting, server.seq = True, -1
        server.blocked = {key: threading.Event() for key in ("poll-held", "input-held")}
        server.release = threading.Event()
        thread = threading.Thread(target=server.serve_forever, args=(0.02,))
        thread.start()
        try:
            subprocess.run([executable, str(server.server_port), str(offline.getsockname()[1])],
                           timeout=20, check=True)
        finally:
            server.release.set()
            server.shutdown()
            thread.join()
        expected = [("/api/env/cic/start", {"cold": False}), ("/api/input/rotor", {"delta": 1})]
        if server.posts != expected:
            raise AssertionError(f"Unexpected requests {server.posts}")


if __name__ == "__main__":
    main(sys.argv[1])
