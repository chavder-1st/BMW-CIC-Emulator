"""Start a disposable CIC machine for the native lab window on macOS."""

import hashlib
import json
import os
from pathlib import Path
import re
import resource
import select
import signal
import socket
import subprocess
import sys
import tempfile
import time

LAB = Path.home() / "Library/Application Support/Chavder CIC Native/CIC-Lab"
MARKS = (b"CicHighEceUsaRoot", b"CicHighEceUsaSecond", b"PApplicationWrapper::HMIApps",
         b"MtpHmi::Registration complete", b"PHMIWrapper::HMIReady")
FILE_LIMIT = 192 << 20


def emit(value):
    print(value, flush=True)


def local_file(root, name):
    if not isinstance(name, str) or Path(name).is_absolute() or ".." in Path(name).parts:
        raise ValueError("relative path required")
    path = (root / name).resolve()
    if not path.is_relative_to(root) or not path.is_file():
        raise ValueError("invalid input")
    return path


def prepare(root, work):
    """Pin the bytes we actually launch. Never pass a source image to the guest."""
    if not (root / "lab.json").exists():
        raise FileNotFoundError("lab.json")
    with local_file(root, "lab.json").open("rb") as stream:
        raw = stream.read(16385)
    if len(raw) > 16384:
        raise ValueError("manifest too large")
    try:
        config = json.loads(raw)
    except json.JSONDecodeError as error:
        raise ValueError("bad manifest") from error
    for key, filename in (("boot", "qnx.ifs"), ("flash", "nor.img"), ("qemu", "qemu-system-sh4")):
        entry = config.get(key) if isinstance(config, dict) else None
        if not isinstance(entry, dict) or not re.fullmatch("[0-9a-f]{64}", str(entry.get("sha256"))):
            raise ValueError("missing digest")
        source = local_file(root, entry.get("path"))
        if not 0 < source.stat().st_size <= FILE_LIMIT:
            raise ValueError("input size")
        if key == "qemu" and not os.access(source, os.X_OK):
            raise PermissionError("board is not executable")
        digest = hashlib.sha256()
        with source.open("rb") as src, (work / filename).open("xb") as dest:
            while block := src.read(1 << 20):
                digest.update(block)
                dest.write(block)
        if digest.hexdigest() != entry["sha256"]:
            raise ValueError("checksum")
    (work / "qemu-system-sh4").chmod(0o500)


def machine(work):
    # Only the generated temporary directory enters the sandbox policy.
    profile = f'''(version 1)
(allow default)
(deny network*)
(allow network* (local unix-socket (subpath "{work}")) (remote unix-socket (subpath "{work}")))
(deny file-read* (subpath "/Users") (subpath "/Volumes"))
(allow file-read-metadata (subpath "/Users"))
(deny file-write*)
(allow file-write* (subpath "{work}") (literal "/dev/null"))
'''
    env = {"PATH": "/usr/bin:/bin", "TMPDIR": str(work), "HOME": str(work), "LC_ALL": "C",
           "CIC_INPUT": str(work / "input.sock"), "CIC_OUTPUT": str(work / "output.sock"),
           "CIC_FRAME": str(work / "frame.rgb"), "CIC_NORESET": "1"}
    base = ["/usr/bin/sandbox-exec", "-p", profile, str(work / "qemu-system-sh4")]
    check = subprocess.run(base + ["-machine", "help"], env=env, cwd=work, stdin=subprocess.DEVNULL,
                           stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, timeout=8)
    if check.returncode or not re.search(rb"^cic\s", check.stdout, re.MULTILINE):
        raise RuntimeError("CIC board unavailable")
    args = base + ["-M", "cic", "-m", "384", "-no-user-config", "-nodefaults",
                   "-display", "none", "-nic", "none", "-monitor", "none", "-no-reboot",
                   "-serial", "null", "-serial", "file:console.log", "-serial", "file:system.log",
                   "-drive", "if=pflash,format=raw,file=nor.img",
                   "-device", "loader,file=qnx.ifs,addr=0x08010000,force-raw=on",
                   "-device", "loader,addr=0x880138e0,cpu-num=0"]
    with (work / "qemu.log").open("xb") as log:
        return subprocess.Popen(args, cwd=work, env=env, stdin=subprocess.DEVNULL, stdout=log, stderr=log)


def interact(work, child, dial):
    deadline = time.monotonic() + 300
    step = 0
    check_at = 0
    while child.poll() is None:
        if select.select([0], [], [], 0.15)[0]:
            data = os.read(0, 4)
            if not data or 0 in data:
                return
            if step == 6:
                for code in data:
                    if code in (13, 14):
                        dial.rotate(1 if code == 14 else -1)
                    elif code in dial.KEYS:
                        dial.key(code, True)
                        time.sleep(0.16)
                        dial.key(code, False)
        now = time.monotonic()
        if now < check_at:
            continue
        check_at = now + 0.45
        if sum(path.stat().st_size for path in work.glob("*.log")) > 24 << 20:
            raise RuntimeError("log limit")
        if step < 5 and (work / "system.log").exists():
            with (work / "system.log").open("rb") as log:
                status = log.read(2 << 20)
            for index, marker in enumerate(MARKS, 1):
                if step < index and marker in status:
                    step = index
                    emit(step)
                    if step == 5:
                        dial.register()
        if step == 5 and dial.configured:
            step = 6
            emit(step)
        if step < 6 and now > deadline:
            raise TimeoutError("boot")
    raise RuntimeError("guest stopped")


def run():
    os.umask(0o077)
    resource.setrlimit(resource.RLIMIT_FSIZE, (FILE_LIMIT, FILE_LIMIT))
    with tempfile.TemporaryDirectory(dir="/private/tmp", prefix="chavder-cic-") as directory:
        work = Path(directory)
        prepare(LAB.resolve(), work)
        runtime = LAB.parent / "IDEmu"
        if not (runtime / "idemu/cic.py").is_file():
            raise FileNotFoundError("IDEmu")
        sys.path.insert(0, str(runtime))
        from idemu import cic

        with socket.socket(socket.AF_UNIX, socket.SOCK_DGRAM) as sender:
            sender.settimeout(0.1)

            def send(command):
                try:
                    sender.sendto(command.encode(), str(work / "input.sock"))
                except OSError:
                    pass  # The guest socket only exists while the board is running.

            dial = cic.VirtualZBE(str(work), send)
            try:
                dial.language = cic.language_code("de_DE")
                child = machine(work)
                try:
                    emit(work)
                    interact(work, child, dial)
                finally:
                    if child.poll() is None:
                        child.terminate()
                        try:
                            child.wait(timeout=3)
                        except subprocess.TimeoutExpired:
                            child.kill()
                            child.wait()
            finally:
                dial.close()


def stop(*unused):
    raise SystemExit(0)


if __name__ == "__main__":
    signal.signal(signal.SIGTERM, stop)
    try:
        run()
    except BrokenPipeError:
        pass
    except Exception as error:
        emit("!" + type(error).__name__)
        sys.exit(1)
