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


def machine(work, gps_enabled=False):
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
    base = ["/usr/bin/sandbox-exec", "-p", profile, str(work / "qemu-system-sh4")]
    return start_board(work, base, gps_enabled)


def start_board(work, base, gps_enabled):
    """Start an isolated board using the sandbox chosen by the launcher."""
    env = {"PATH": "/usr/bin:/bin", "TMPDIR": str(work), "HOME": str(work), "LC_ALL": "C",
           "CIC_INPUT": str(work / "input.sock"), "CIC_OUTPUT": str(work / "output.sock"),
           "CIC_FRAME": str(work / "frame.rgb"), "CIC_NORESET": "1"}
    check = subprocess.run(base + ["-machine", "help"], env=env, cwd=work, stdin=subprocess.DEVNULL,
                           stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, timeout=8)
    if check.returncode or not re.search(rb"^cic\s", check.stdout, re.MULTILINE):
        raise RuntimeError("CIC board unavailable")
    serial = ["-chardev", "socket,id=gps,path=" + str(work / "gps.sock") + ",server=on,wait=off",
              "-serial", "chardev:gps"] if gps_enabled else ["-serial", "null"]
    args = base + ["-M", "cic", "-m", "384", "-no-user-config", "-nodefaults",
                   "-display", "none", "-nic", "none", "-monitor", "none", "-no-reboot",
                   *serial, "-serial", "file:console.log", "-serial", "file:system.log",
                   "-drive", "if=pflash,format=raw,file=nor.img",
                   "-device", "loader,file=qnx.ifs,addr=0x08010000,force-raw=on",
                   "-device", "loader,addr=0x880138e0,cpu-num=0"]
    with (work / "qemu.log").open("xb") as log:
        return subprocess.Popen(args, cwd=work, env=env, stdin=subprocess.DEVNULL, stdout=log, stderr=log)


def simulate_power(dial):
    """Reply only to the local guest's three power subscriptions."""
    keys = (0x430, 0x432, 0xc10)
    if not set(keys).issubset(getattr(dial, "subs", {}).get((0xd1, 2), set())):
        return False
    try:
        from idemu.most import MostCar
        car = MostCar(None)
        values = [car.status_for(0xd1, 2, key) for key in keys]
    except (ImportError, AttributeError, TypeError, ValueError):
        return False
    if values != [bytes([3]), bytes([0]), bytes([0, 0, 0, 16])]:
        return False
    for key, data in zip(keys, values):
        header = bytes((0, 12 + len(data), 2, 0, 1, 2, 0xd1, 2, key >> 8, key & 255, 12, 1))
        if not dial.send_cmd("t " + (header + data).hex()):
            return False
    return True


LANGUAGES = {60: "en_GB", 61: "es_ES", 62: "fr_FR", 63: "de_DE"}


def change_language(dial, code):
    """Acknowledge dispatch to the local emulator, not guest rendering."""
    try:
        from idemu import cic
        dial.set_language(cic.language_code(LANGUAGES[code]))
    except (ImportError, AttributeError, KeyError, TypeError, ValueError, OSError):
        emit("lang-")
    else:
        emit(f"lang{code}")


class GuestIndicator:
    """One pending display change, only after the local guest subscribes."""

    def __init__(self, dial, traffic=False):
        self.dial = dial
        self.traffic = traffic
        self.block = 0x40 if traffic else 0xed
        self.properties = (0x450,) if traffic else (0xc51, 0xc75)
        self.registered = False
        self.pending = None

    def unavailable(self):
        self.pending = None
        self.registered = False
        if self.traffic:
            emit("tp-")

    def request(self, active):
        if not callable(getattr(self.dial, "_tel", None)) or not isinstance(getattr(self.dial, "subs", None), dict):
            return self.unavailable()
        if not self.registered:
            if not active:
                if self.traffic:
                    emit("tp0")
                return
            try:
                if not self.dial.send_cmd(f"t 000c0701000100000102{self.block:02x}01"):
                    return self.unavailable()
            except (AttributeError, TypeError, OSError):
                return self.unavailable()
            self.registered = True
        self.pending = active
        self.deadline = time.monotonic() + 12

    def update(self):
        if self.pending is None:
            return
        if time.monotonic() >= self.deadline:
            return self.unavailable()
        requested = self.dial.subs.get((self.block, 1))
        if not requested or not all(key in requested for key in self.properties):
            return
        value = int(self.pending)
        try:
            for key in self.properties:
                self.dial._tel(key, [value], fblock=self.block)
        except (AttributeError, TypeError, ValueError, OSError):
            return self.unavailable()
        self.pending = None
        if self.traffic:
            emit(f"tp{value}")


def interact(work, child, dial, signals=None, stage=emit, read_frame=None):
    indicator = GuestIndicator(dial)
    traffic = GuestIndicator(dial, traffic=True)
    power_sent = False
    previous = None
    status = b""
    deadline = time.monotonic() + 300
    step = 0
    check_at = 0
    while child.poll() is None:
        if select.select([0], [], [], 0.05 if read_frame else 0.15)[0]:
            data = os.read(0, 4)
            if not data or 0 in data:
                return
            if step == 6:
                for code in data:
                    if code == 28 and not power_sent:
                        power_sent = simulate_power(dial)
                        emit("+power" if power_sent else "-power")
                    elif code in (26, 27):
                        indicator.request(code == 26)
                    elif code in (56, 57):
                        traffic.request(code == 56)
                    elif code in LANGUAGES:
                        change_language(dial, code)
                    elif not signals and code in (20, 21):
                        volts = 124 if code == 20 else 138
                        if dial.send_cmd("v " + str(volts)):
                            emit("v" + str(volts))
                    elif signals and 20 <= code <= 25:
                        signals.command(code)
                    elif code in (13, 14):
                        dial.rotate(1 if code == 14 else -1)
                    elif code in dial.KEYS:
                        dial.key(code, True)
                        time.sleep(0.16)
                        dial.key(code, False)
        if read_frame:
            read_frame()
        now = time.monotonic()
        if now < check_at:
            continue
        check_at = now + 0.45
        if sum(path.stat().st_size for path in work.glob("*.log")) > 24 << 20:
            raise RuntimeError("log limit")
        if (step < 5 or signals) and (work / "system.log").exists():
            with (work / "system.log").open("rb") as log:
                if step >= 5 and log.seek(0, os.SEEK_END) > 2 << 20:
                    log.seek(-(2 << 20), os.SEEK_END)
                else:
                    log.seek(0)
                status = log.read(2 << 20)
            for index, marker in enumerate(MARKS, 1):
                if step < index and marker in status:
                    step = index
                    stage(step)
                    if step == 5:
                        dial.register()
        if step == 5 and dial.configured:
            step = 6
            stage(step)
        indicator.update()
        traffic.update()
        if signals:
            report = signals.report(status)
            if report != previous:
                emit(report)
                previous = report
        if step < 6 and now > deadline:
            raise TimeoutError("boot")
    raise RuntimeError("guest stopped")


def session(work, runtime, launch=machine, stage=emit, read_frame=None):
    """Share the controller, optional GPS and shutdown path with the container."""
    if not (runtime / "idemu/cic.py").is_file():
        raise FileNotFoundError("IDEmu")
    sys.path.insert(0, str(runtime))
    from idemu import cic

    with socket.socket(socket.AF_UNIX, socket.SOCK_DGRAM) as sender:
        sender.settimeout(0.1)

        def send(command):
            try:
                return sender.sendto(command.encode(), str(work / "input.sock"))
            except OSError:
                pass  # The guest socket only exists while the board is running.

        signals = None
        dial = cic.VirtualZBE(str(work), send)
        try:
            dial.language = cic.language_code("de_DE")
            if (runtime / "idemu/antaris.py").is_file() and (runtime / "idemu/gps.py").is_file():
                from idemu import gps, antaris
                sys.path.insert(0, str(Path(__file__).resolve().parent))
                from cic_signals import Signals
                signals = Signals(gps, antaris, work, send)
            child = launch(work, bool(signals))
            try:
                emit(work)
                if signals:
                    signals.start()
                interact(work, child, dial, signals, stage, read_frame)
            finally:
                if child.poll() is None:
                    child.terminate()
                    try:
                        child.wait(timeout=3)
                    except subprocess.TimeoutExpired:
                        child.kill()
                        child.wait()
        finally:
            if signals:
                signals.close()
            dial.close()


def run():
    os.umask(0o077)
    resource.setrlimit(resource.RLIMIT_FSIZE, (FILE_LIMIT, FILE_LIMIT))
    with tempfile.TemporaryDirectory(dir="/private/tmp", prefix="chavder-cic-") as directory:
        work = Path(directory)
        prepare(LAB.resolve(), work)
        runtime = LAB.parent / "IDEmu"
        session(work, runtime)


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
