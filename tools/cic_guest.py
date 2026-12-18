"""Private binary bridge for the non-root Linux CIC lab container."""

import hashlib
import importlib.util
import os
from pathlib import Path
import resource
import select
import signal
import stat
import struct
import sys
import tempfile
import time

# Load the shared controller without adding an input directory to sys.path.
spec = importlib.util.spec_from_file_location("cic_lab", Path(__file__).with_name("cic-lab.py"))
lab = importlib.util.module_from_spec(spec)
spec.loader.exec_module(lab)

INPUT = struct.Struct("<II32s32s")
PACKET = struct.Struct("<4sI")
HEADER = struct.Struct("<IIII16x")
RGB_SIZE = 1280 * 480 * 3


def read_exact(size):
    # Stay on fd 0 throughout. The controller reads the next byte with os.read.
    data = bytearray()
    while len(data) < size:
        block = os.read(0, size - len(data))
        if not block:
            raise EOFError
        data.extend(block)
    return data


def prepare(work):
    boot, flash, boot_hash, flash_hash = INPUT.unpack(read_exact(INPUT.size))
    if not (0 < boot <= lab.FILE_LIMIT and 0 < flash <= lab.FILE_LIMIT):
        raise ValueError("input size")
    for filename, size, expected in (("qnx.ifs", boot, boot_hash), ("nor.img", flash, flash_hash)):
        digest = hashlib.sha256()
        with (work / filename).open("xb") as dest:
            while size:
                block = read_exact(min(size, 1 << 20))
                digest.update(block)
                dest.write(block)
                size -= len(block)
        if digest.digest() != expected:
            raise ValueError("checksum")


def frame(path, previous):
    """Match the native reader. Ignore torn, stale and replaced frames."""
    try:
        fd = os.open(path, os.O_RDONLY | os.O_NONBLOCK | os.O_NOFOLLOW | os.O_CLOEXEC | os.O_NOCTTY)
        try:
            before = os.fstat(fd)
            if not stat.S_ISREG(before.st_mode) or before.st_size != HEADER.size + RGB_SIZE:
                return None
            header = os.pread(fd, HEADER.size, 0)
            if len(header) != HEADER.size:
                return None
            magic, sequence, width, height = HEADER.unpack(header)
            if (magic, width, height) != (0x52464449, 1280, 480) or sequence == previous:
                return None
            rgb = os.pread(fd, RGB_SIZE, HEADER.size)
            if len(rgb) != RGB_SIZE or os.pread(fd, HEADER.size, 0) != header:
                return None
            after = path.lstat()
            if (os.path.samestat(before, after) and before.st_size == after.st_size
                    and before.st_mtime_ns == after.st_mtime_ns):
                return sequence, rgb
        finally:
            os.close(fd)
    except OSError:
        pass
    return None


def output_channel():
    # Keep both the shared launcher's diagnostics and any third-party prints
    # off the protocol pipe. The duplicate is not inherited by the board.
    out = os.dup(1)
    with open(os.devnull, "wb") as null:
        os.dup2(null.fileno(), 1)
        os.dup2(null.fileno(), 2)
    os.set_blocking(out, False)
    return out


def send(out, tag, value, body=b""):
    # Bound backpressure to one frame. A stalled reader must not orphan QEMU.
    deadline = time.monotonic() + 5
    for data in (PACKET.pack(tag, value), body):
        pending = memoryview(data)
        while pending:
            try:
                pending = pending[os.write(out, pending):]
            except BlockingIOError:
                remaining = deadline - time.monotonic()
                if remaining <= 0 or not select.select([], [out], [], remaining)[1]:
                    raise BrokenPipeError from None


def run(out, root, scratch):
    os.umask(0o077)
    resource.setrlimit(resource.RLIMIT_FSIZE, (lab.FILE_LIMIT, lab.FILE_LIMIT))
    with tempfile.TemporaryDirectory(dir=scratch, prefix="cic-") as directory:
        work = Path(directory)
        try:
            prepare(work)
        except (ValueError, EOFError):
            send(out, b"FAIL", 1)
            return 1

        def launch(path, gps):
            return lab.start_board(path, [str(root / "qemu-system-sh4")], gps)

        def stage(step):
            send(out, b"STEP", step)

        previous = None

        def read_frame():
            nonlocal previous
            image = frame(work / "frame.rgb", previous)
            if image is not None:
                previous, rgb = image
                send(out, b"RGB3", previous, rgb)

        stage(0)
        lab.session(work, root / "IDEmu", launch, stage, read_frame)
    return 0


def main():
    out = output_channel()
    signal.signal(signal.SIGTERM, lab.stop)
    try:
        if sys.platform != "linux" or os.geteuid() == 0:
            send(out, b"FAIL", 4)
            return 1
        try:
            return run(out, Path("/opt/cic"), Path("/work"))
        except BrokenPipeError:
            raise
        except Exception as error:
            send(out, b"FAIL", 3 if isinstance(error, TimeoutError) else 2)
            return 1
    except BrokenPipeError:
        return 0
    finally:
        os.close(out)


if __name__ == "__main__":
    sys.exit(main())
