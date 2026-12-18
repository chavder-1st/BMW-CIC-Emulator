"""Launch a verified local guest with a native desktop and a private Linux container."""

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import threading
import uuid

TAG = "chavder-cic-lab:1"
LIMIT = 192 << 20


def docker():
    """Only use a local Docker Engine. Do not send guest data to a remote context."""
    cli = shutil.which("docker")
    if not cli:
        raise RuntimeError("Docker is not installed")
    if os.environ.get("DOCKER_HOST"):
        raise RuntimeError("Unset DOCKER_HOST and select a local Docker context")
    name = subprocess.check_output([cli, "context", "show"], text=True, timeout=10).strip()
    if not re.fullmatch(r"[a-zA-Z0-9._-]+", name) or name.startswith("-"):
        raise RuntimeError("Invalid Docker context")
    endpoint = subprocess.check_output(
        [cli, "context", "inspect", name, "--format", "{{.Endpoints.docker.Host}}"],
        text=True, timeout=10).strip()
    if not endpoint.startswith(("unix:///", "npipe:////./pipe/")):
        raise RuntimeError("Use a local Docker socket or Windows named pipe")
    return [cli, "--context", name]

def load_images(root):
    root = root.resolve(strict=True)

    def read(name, limit):
        if not isinstance(name, str) or Path(name).anchor or ".." in Path(name).parts:
            raise ValueError("Expected relative input path")
        path = (root / name).resolve(strict=True)
        if not path.is_relative_to(root) or not path.is_file() or not 0 < path.stat().st_size <= limit:
            raise ValueError("Invalid input or file size")
        with path.open("rb") as stream:
            data = stream.read(limit + 1)
        if not 0 < len(data) <= limit:
            raise ValueError("Invalid input size")
        return data

    cfg = json.loads(read("lab.json", 16384))

    def checked(key):
        entry = cfg.get(key) if isinstance(cfg, dict) else None
        if not isinstance(entry, dict):
            raise ValueError("Missing image entry")
        data = read(entry.get("path"), LIMIT)
        if hashlib.sha256(data).hexdigest() != entry.get("sha256"):
            raise ValueError("Image digest mismatch")
        return data

    return checked("boot"), checked("flash")


def container_args(engine, name, image):
    return engine + ["run", "--rm", "-i", "--name", name, "--pull=never",
                     "--network=none", "--read-only", "--log-driver=none",
                     "--user=1000:1000", "--cap-drop=ALL", "--security-opt=no-new-privileges",
                     "--pids-limit=64", "--memory=1536m", "--memory-swap=1536m",
                     "--tmpfs=/work:rw,nosuid,nodev,noexec,uid=1000,gid=1000,mode=0700,size=512m",
                     "--env=TMPDIR=/work", "--env=HOME=/work", image]


def send_images(stream, images):
    import struct
    header = struct.pack("<II32s32s", *(len(x) for x in images),
                         *(hashlib.sha256(x).digest() for x in images))
    for chunk in (header, *images):
        stream.write(chunk)
    stream.flush()


def finish(process):
    if process is not None and process.poll() is None:
        process.terminate()
        try:
            process.wait(4)
        except subprocess.TimeoutExpired:
            process.kill()
            process.wait()


def launch(backend, desktop, images, cwd):
    # The window owns the read end of the video pipe. Keep the write end open
    # until any startup dialog has closed and the guest takes over.
    reader, writer = os.pipe()
    guest = ui = None
    try:
        ui = subprocess.Popen(desktop, stdin=reader, stdout=subprocess.PIPE, cwd=cwd)
        with ui.stdout as controls:
            first = controls.read(1)
            if first != b"\xff":
                return 0 if not first and ui.wait(5) == 0 else 1
            guest = subprocess.Popen(backend, stdin=subprocess.PIPE, stdout=writer, cwd=cwd)
            os.close(writer)
            writer = None
            # Bound a stuck image transfer. The ordinary interactive run is unlimited.
            watchdog = threading.Timer(100, finish, args=(guest,))
            watchdog.daemon = True
            watchdog.start()
            try:
                send_images(guest.stdin, images)
            finally:
                watchdog.cancel()
            while True:
                data = controls.read(1)
                if not data:
                    return 1
                if data[0] not in (*range(15), 28, 56, 57):
                    raise ValueError("Unexpected desktop command")
                guest.stdin.write(data)
                guest.stdin.flush()
                if data == b"\0":
                    break
            guest.stdin.close()
            result = ui.wait(6)
            if result:
                return result
            # Docker can still be forwarding the last frame when the window
            # closes. Keep the read end alive and discard that tail on stop.
            # POSIX children share our file status flags. SDL uses nonblocking I/O.
            if os.name != "nt":
                os.set_blocking(reader, True)
            watchdog = threading.Timer(12, finish, args=(guest,))
            watchdog.daemon = True
            watchdog.start()
            try:
                while os.read(reader, 65536):
                    pass
                return guest.wait(3)
            finally:
                watchdog.cancel()
    finally:
        os.close(reader)
        if writer is not None:
            os.close(writer)
        finish(guest)
        finish(ui)
        if guest is not None and guest.stdin and not guest.stdin.closed:
            try:
                guest.stdin.close()
            except OSError:
                pass


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--lab", required=True, type=Path, help="Local directory containing lab.json")
    parser.add_argument("--desktop", required=True, type=Path, help="Native chavder-cic executable")
    parser.add_argument("--de", action="store_true", help="German desktop")
    options = parser.parse_args()
    root = options.lab.resolve(strict=True)
    desktop_path = options.desktop.resolve(strict=True)
    if not desktop_path.is_file():
        raise ValueError("Desktop application missing")
    engine = docker()
    image = subprocess.check_output(engine + ["image", "inspect", TAG, "--format", "{{.Id}}"],
                                    text=True, timeout=15).strip()
    if not re.fullmatch(r"sha256:[0-9a-f]{64}", image):
        raise RuntimeError("Missing Linux runtime")
    marker = root / "runtime.id"
    if marker.exists() and marker.read_text(encoding="ascii").strip() != image:
        raise ValueError("Wrong Linux runtime for this lab")
    images = load_images(root)
    captures = root / "Captures"
    captures.mkdir(mode=0o700, exist_ok=True)
    if captures.is_symlink() or captures.resolve().parent != root:
        raise ValueError("Invalid capture folder")
    name = "chavder-cic-" + uuid.uuid4().hex
    try:
        return launch(container_args(engine, name, image),
                      [str(desktop_path), "--lab-de" if options.de else "--lab"], images, captures)
    finally:
        # --rm removes the container on a normal stop. Also handle a killed client.
        subprocess.run(engine + ["rm", "-f", name], timeout=15, stdout=subprocess.DEVNULL,
                       stderr=subprocess.DEVNULL)


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, ValueError, RuntimeError, subprocess.SubprocessError) as error:
        print("CIC Lab could not start or lost the guest. Check the local Docker Engine, "
              "runtime, desktop and private images. (" + type(error).__name__ + ")", file=sys.stderr)
        sys.exit(1)
