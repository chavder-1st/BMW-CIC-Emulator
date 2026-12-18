"""A disposable loopback service simulates delayed startup and an empty catalog."""

import socket
import subprocess
import sys
import tempfile
import time
from pathlib import Path


def serve():
    from http.server import BaseHTTPRequestHandler, HTTPServer

    class Handler(BaseHTTPRequestHandler):
        def do_GET(self):
            if self.path != "/api/state":
                return self.send_error(404)
            self.server.requests += 1
            if self.server.requests == 1:
                return self.send_error(503)
            self.send_response(200)
            self.end_headers()
            self.wfile.write(b'{"envs":[],"running":null}')

    with HTTPServer(("127.0.0.1", int(sys.argv[-1])), Handler) as server:
        server.requests = 0
        server.serve_forever()


def test(executable):
    with tempfile.TemporaryDirectory(prefix="cic service ") as folder:
        package = Path(folder) / "idemu"
        package.mkdir()
        (package / "__init__.py").touch()
        (package / "__main__.py").write_bytes(Path(__file__).read_bytes())
        with socket.socket() as sock:
            sock.bind(("127.0.0.1", 0))
            address = sock.getsockname()
        subprocess.run([executable, folder, str(address[1])], timeout=15, check=True)
        for _ in range(40):
            with socket.socket() as sock:
                sock.settimeout(0.1)
                if sock.connect_ex(address) != 0:
                    print("CIC service startup, retry, attachment and shutdown passed.")
                    return
            time.sleep(0.05)
        raise AssertionError("Owned service still listening after shutdown")


if __name__ == "__main__":
    if __package__ == "idemu":
        serve()
    else:
        test(sys.argv[1])
