"""Verify the host launcher with synthetic Python peers and no Docker, SDL or firmware."""

import hashlib
import json
import os
from pathlib import Path
import struct
import subprocess
import sys
import tempfile
import threading


HERE = Path(__file__).resolve()
PYTHON = [sys.executable, "-I", "-B", str(HERE)]
INPUT = struct.Struct("<II32s32s")
PACKET = struct.Struct("<4sI")
# Larger than typical pipe buffers. Include NUL, Ctrl-Z and CR/LF on every OS.
BOOT = bytes(range(256)) * 513 + b"\r\n"
FLASH = b"\xff\x00\x1a\r\n" * 32769
RGB = bytes(range(256)) * (1280 * 480 * 3 // 256)
COMMANDS = bytes(range(1, 15)) + bytes((28, 56, 57))


def digest(data):
    return hashlib.sha256(data).digest()


def expect(expected):
    if sys.stdin.buffer.read(len(expected)) != expected:
        raise AssertionError("Corrupt or truncated lab stream")


def send(data):
    sys.stdout.buffer.write(data)
    sys.stdout.buffer.flush()


def backend(work, failure):
    expect(INPUT.pack(len(BOOT), len(FLASH), digest(BOOT), digest(FLASH)))
    expect(BOOT)
    expect(FLASH)
    if failure:
        (work / "failure-injected").touch()
        send(PACKET.pack(b"FAIL", 2))
        return 2
    send(PACKET.pack(b"STEP", 6))
    send(PACKET.pack(b"RGB3", 42) + RGB)
    expect(COMMANDS)
    # Require a full round trip before the GUI can request shutdown.
    send(PACKET.pack(b"RGB3", 43) + RGB[::-1])
    expect(b"\0")
    # The desktop has closed its input by the time the final frame is flushed.
    send(PACKET.pack(b"RGB3", 44) + RGB)
    (work / "stopped").touch()
    return 0


def desktop(work, failure):
    send(b"\xff")
    if failure:
        expect(PACKET.pack(b"FAIL", 2))
        return 1
    expect(PACKET.pack(b"STEP", 6))
    expect(PACKET.pack(b"RGB3", 42) + RGB)
    send(COMMANDS)
    expect(PACKET.pack(b"RGB3", 43) + RGB[::-1])
    (work / "received").touch()
    send(b"\0")
    return 0


def verify_images(load_images, work):
    root = work / "private images"
    root.mkdir()
    (root / "boot").write_bytes(BOOT)
    (root / "flash").write_bytes(FLASH)
    (work / "outside").write_bytes(BOOT)
    manifest = root / "lab.json"
    config = {"boot": {"path": "boot", "sha256": digest(BOOT).hex()},
              "flash": {"path": "flash", "sha256": digest(FLASH).hex()}}

    def rejected(raw):
        manifest.write_text(raw, encoding="utf-8")
        try:
            load_images(root)
        except (ValueError, OSError):
            return
        raise AssertionError("Invalid manifest or image accepted")

    rejected("{")
    rejected("{}")
    paths = ["../outside", str((root / "boot").resolve()), "missing"]
    try:
        (root / "link").symlink_to(work / "outside")
    except (OSError, NotImplementedError):
        pass  # Some Windows accounts cannot create symbolic links.
    else:
        paths.append("link")
    for path in paths:
        config["boot"]["path"] = path
        rejected(json.dumps(config))
    config["boot"]["path"] = "boot"
    for name in ("boot", "flash"):
        original = config[name]["sha256"]
        config[name]["sha256"] = "0" * 64
        rejected(json.dumps(config))
        config[name]["sha256"] = original
    manifest.write_text(json.dumps(config), encoding="utf-8")
    images = load_images(root)
    if images != (BOOT, FLASH):
        raise AssertionError("Wrong image content or order")
    return images


def verify_launch(work):
    sys.path.insert(0, str(HERE.parents[2] / "tools"))
    import run_lab

    images = verify_images(run_lab.load_images, work)
    for mode in ("success", "failure"):
        command = PYTHON + ["backend", str(work), mode]
        gui = PYTHON + ["desktop", str(work), mode]
        try:
            result = run_lab.launch(command, gui, images, work)
        except (OSError, RuntimeError, subprocess.CalledProcessError, ValueError):
            if mode != "failure":
                raise
            result = 1
        if not isinstance(result, int) or (result == 0) != (mode == "success"):
            raise AssertionError(f"Unexpected launcher result for {mode}: {result}")
        if mode == "success" and not all((work / name).is_file() for name in ("received", "stopped")):
            raise AssertionError("The launcher returned before both peers finished")
        if mode == "failure" and not (work / "failure-injected").is_file():
            raise AssertionError("The failure test did not reach the backend")


if __name__ == "__main__":
    if len(sys.argv) == 1:
        with tempfile.TemporaryDirectory(prefix="CIC launcher ") as directory:
            subprocess.run(PYTHON + ["verify", directory], timeout=25, check=True)
        print("Portable image validation, binary relay and shutdown passed.")
    elif sys.argv[1] == "verify":
        verify_launch(Path(sys.argv[2]))
    else:
        # Bound both peers, even if a broken relay strands one on a blocking read.
        watchdog = threading.Timer(10, os._exit, args=(124,))
        watchdog.daemon = True
        watchdog.start()
        peer = {"desktop": desktop, "backend": backend}[sys.argv[1]]
        sys.exit(peer(Path(sys.argv[2]), sys.argv[3] == "failure"))
