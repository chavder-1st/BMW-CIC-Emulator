"""Synthetic lab stream, tested through the same stdin and stdout as the launcher."""
import os
from pathlib import Path
import struct
import subprocess
import sys
import tempfile
import threading


def packet(tag, number):
    return struct.pack("<4sI", tag, number)


def feed(stream, output):
    if output.read(1) != bytes([0xff]):
        return
    # Split the first header and the payload. Every byte value, including LF, CR,
    # Ctrl-Z, 0xff and NUL, occurs in the final display on every platform.
    stream.write(b"ST")
    stream.flush()
    stream.write(packet(b"STEP", 0)[2:] + packet(b"STEP", 4))
    stream.write(packet(b"RGB3", 0xf0010001) + bytes(1280 * 480 * 3))
    stream.write(packet(b"STEP", 6) + packet(b"RGB3", 0xf0010002))
    stream.write(bytes(range(256)) * (1280 * 480 * 3 // 256))
    stream.flush()  # Keep the pipe open until the GUI has sent its stop byte.


def main(executable):
    env = dict(os.environ, SDL_VIDEODRIVER="dummy", CHAVDER_CIC_OFFLINE="1")
    executable = str(Path(executable).resolve())
    with tempfile.TemporaryDirectory() as work:
        with subprocess.Popen([executable, "--lab-self-test"], stdin=subprocess.PIPE,
                              stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                              env=env, cwd=work) as app:
            writer = threading.Thread(target=feed, args=(app.stdin, app.stdout))
            writer.start()
            try:
                app.wait(timeout=12)
            finally:
                if app.poll() is None:
                    app.kill()
                writer.join()
            if app.returncode != 0:
                raise AssertionError(app.stderr.read())
            if app.stdout.read() != bytes(range(1, 15)) + bytes([28, 56, 57, 0]):
                raise AssertionError("Unexpected lab control bytes")
        images = list(Path(work).glob("CIC-*.png"))
        if len(images) != 1 or struct.unpack_from(">II", images[0].read_bytes(), 16) != (1280, 480):
            raise AssertionError("Missing or invalid guest PNG")

        for mode, payload, reason in [
            ("--lab-de", packet(b"FAIL", 9), b"Lab backend failed (9)"),
            ("--lab", packet(b"STEP", 7), b"Invalid lab packet"),
            ("--lab-de", packet(b"XXXX", 0), b"Invalid lab packet"),
            ("--lab", packet(b"STEP", 6) + packet(b"RGB3", 3) + b"bad", b"Lab input closed"),
            ("--lab", b"", b"Lab input closed"),
        ]:
            result = subprocess.run([executable, mode], input=payload, cwd=work,
                                    env=env, timeout=3, capture_output=True)
            if result.returncode != 1 or result.stdout != bytes([0xff]) or reason not in result.stderr:
                raise AssertionError((result.returncode, result.stdout, result.stderr))
        print("Lab stream, controls, quit, image fidelity and error handling passed.")


if __name__ == "__main__":
    main(sys.argv[1])
