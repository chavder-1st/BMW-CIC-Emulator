"""Private-pipe tests for the portable CIC guest. No Docker or BMW files needed."""

import hashlib
import os
from pathlib import Path
import runpy
import select
import shlex
import struct
import subprocess
import sys
import tempfile
import time
import unittest
from unittest.mock import patch


SCRIPT = Path(__file__).resolve().parents[2] / "tools/cic_guest.py"
BOOT = b"synthetic boot"
FLASH = b"synthetic flash"
RGB = b"\x00\x7f\xff" * (1280 * 480)
PACKET = struct.Struct("<4sI")

# Use temporary paths explicitly inside the test process. Production has no
# options to supply a board or directory from the host.
RUN = """
import os, runpy, sys
from pathlib import Path
module = runpy.run_path(sys.argv[1])
out = module["output_channel"]()
sys.exit(module["run"](out, Path(sys.argv[2]), Path(sys.argv[3])))
"""
BOARD = """
import os, sys, struct, time
from pathlib import Path
if sys.argv[1:] == ["-machine", "help"]:
    print("cic Synthetic board")
    sys.exit(0)
assert sys.argv[sys.argv.index("-nic") + 1] == "none"
assert Path("qnx.ifs").read_bytes() == b"synthetic boot"
assert Path("nor.img").read_bytes() == b"synthetic flash"
target = Path(os.environ["CIC_FRAME"])
def display(sequence):
    pixels = bytes((0,127,255)) * (1280 * 480)
    Path("next").write_bytes(struct.pack("<4I16x", 0x52464449, sequence, 1280, 480) + pixels)
    Path("next").replace(target)
display(0)
while not Path("start").exists(): time.sleep(.02)
Path("system.log").write_text("CicHighEceUsaRoot CicHighEceUsaSecond PApplicationWrapper::HMIApps "
                              "MtpHmi::Registration complete PHMIWrapper::HMIReady")
while not Path("ok").exists(): time.sleep(.02)
display(42)
time.sleep(20)
"""
CONTROLLER = """
from pathlib import Path
def language_code(value): return value
class VirtualZBE:
    KEYS = {8}
    configured = False
    def __init__(self, path, send):
        print("diagnostics must not be sent over the wire", flush=True)
        self.work = Path(path)
    def register(self): self.configured = True
    def key(self, code, down):
        if code == 8 and not down: (self.work / "ok").touch()
    def close(self): pass
"""


def upload(boot=len(BOOT), flash=len(FLASH)):
    return (struct.pack("<II32s32s", boot, flash, hashlib.sha256(BOOT).digest(),
                        hashlib.sha256(FLASH).digest()) + BOOT + FLASH)


def read_exact(stream, count):
    end = time.monotonic() + 8
    data = bytearray()
    while len(data) < count:
        if not select.select([stream], [], [], max(0, end - time.monotonic()))[0]:
            raise TimeoutError("guest packet timed out")
        chunk = os.read(stream.fileno(), count - len(data))
        if not chunk:
            raise EOFError("short guest packet")
        data.extend(chunk)
    return data


class GuestTests(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name)
        self.work = self.root / "work"
        self.work.mkdir()
        package = self.root / "IDEmu/idemu"
        package.mkdir(parents=True)
        (package / "__init__.py").touch()
        (package / "cic.py").write_text(CONTROLLER)
        (self.root / "board.py").write_text(BOARD)
        board = self.root / "qemu-system-sh4"
        board.write_text("#!/bin/sh\nexec " + shlex.join(
            [sys.executable, "-IB", str(self.root / "board.py")]) + ' "$@"\n')
        board.chmod(0o700)
        self.command = [sys.executable, "-IB", "-c", RUN, str(SCRIPT), str(self.root), str(self.work)]

    def test_bad_inputs(self):
        for bad in (b"", upload()[:70], upload()[:-1], upload(0), upload(flash=193 << 20),
                    upload().replace(BOOT, b"x" * len(BOOT)), upload()[:-1] + b"!"):
            with self.subTest(length=len(bad)):
                run = subprocess.run(self.command, input=bad, capture_output=True, timeout=8)
                self.assertEqual(run.returncode, 1)
                self.assertEqual(run.stdout, PACKET.pack(b"FAIL", 1))
                self.assertEqual(run.stderr, b"")
                self.assertFalse(list(self.work.iterdir()))

    def test_no_buffered_read_ahead(self):
        # The control byte follows flash in the same write. Leave stdin open.
        with subprocess.Popen(self.command, stdin=subprocess.PIPE, stdout=subprocess.PIPE) as child:
            try:
                child.stdin.write(upload() + b"\0")
                child.stdin.flush()
                self.assertEqual(child.wait(timeout=8), 0)
                self.assertEqual(child.stdout.read(), PACKET.pack(b"STEP", 0))
            finally:
                if child.poll() is None:
                    child.terminate()
        self.assertFalse(list(self.work.iterdir()))

    def test_boot_and_live_frames(self):
        with subprocess.Popen(self.command, stdin=subprocess.PIPE, stdout=subprocess.PIPE) as child:
            try:
                def packet(tag, value):
                    self.assertEqual(read_exact(child.stdout, 8), PACKET.pack(tag, value))
                child.stdin.write(upload())
                child.stdin.flush()
                packet(b"STEP", 0)
                packet(b"RGB3", 0)
                self.assertEqual(read_exact(child.stdout, len(RGB)), RGB)
                work, = self.work.iterdir()
                (work / "start").touch()
                for step in range(1, 7):
                    packet(b"STEP", step)
                child.stdin.write(bytes([8]))
                child.stdin.flush()
                packet(b"RGB3", 42)
                self.assertEqual(read_exact(child.stdout, len(RGB)), RGB)
                child.stdin.close()
                self.assertEqual(child.wait(timeout=8), 0)
                self.assertEqual(child.stdout.read(), b"")
            finally:
                if child.poll() is None:
                    child.terminate()
        self.assertFalse(list(self.work.iterdir()))

    def test_ignore_unstable_frames(self):
        frame = runpy.run_path(str(SCRIPT))["frame"]
        path = self.work / "frame.rgb"
        valid = struct.pack("<4I16x", 0x52464449, 7, 1280, 480) + RGB
        for data in (valid[:-1], valid + b"!", b"BAD!" + valid[4:], valid[:8] + bytes(8) + valid[16:]):
            path.write_bytes(data)
            self.assertIsNone(frame(path, None))
        path.write_bytes(valid)
        link = self.work / "link"
        link.symlink_to(path)
        self.assertIsNone(frame(link, None))
        self.assertIsNone(frame(path, 7))
        self.assertEqual(frame(path, None), (7, RGB))
        with patch("os.pread", side_effect=[valid[:32], RGB, bytes(32)]):
            self.assertIsNone(frame(path, None))


if __name__ == "__main__":
    unittest.main()
