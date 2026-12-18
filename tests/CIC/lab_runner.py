"""Exercise the disposable lab with a synthetic board and controller."""

import contextlib
import hashlib
import io
import json
import os
from pathlib import Path
import select
import runpy
import subprocess
import sys
import tempfile
from types import SimpleNamespace


SCRIPT = Path(__file__).resolve().parents[2] / "tools/cic-lab.py"
BOARD = b"""#!/bin/sh
if [ "$1" = "-machine" ]; then
    echo 'cic Synthetic board'
    exit
fi
case " $* " in
    *" -display none -nic none -monitor none "*) ;;
    *) exit 1 ;;
esac
echo temporary > nor.img
echo 'CicHighEceUsaRoot CicHighEceUsaSecond PApplicationWrapper::HMIApps' > system.log
echo 'MtpHmi::Registration complete PHMIWrapper::HMIReady' >> system.log
while :; do /bin/sleep 1; done
"""
CONTROLLER = """
class VirtualZBE:
    KEYS = {8}
    configured = False
    def __init__(self, path, send):
        self.subs = {(0xd1, 2): {0x430, 0x432, 0xc10}}
    def send_cmd(self, line):
        if line.startswith("t ") and line[14:18] == "d102": return True
        if line == "t 000c0701000100000102ed01":
            self.subs[(0xed, 1)] = {0xc51, 0xc75}
            return True
        if line == "t 000c07010001000001024001":
            self.subs[(0x40, 1)] = {0x450}
            return True
        if line in ("v 138", "v 124"): return True
    def _tel(self, function, data, fblock):
        if fblock == 0x40:
            assert function == 0x450 and data in ([0], [1])
            print("traffic", data[0], flush=True)
            return
        assert function in (0xc51, 0xc75) and fblock == 0xed
        if function == 0xc51: return
        print("indicator", data[0], flush=True)
    def register(self): self.configured = True
    def set_language(self, code): print(code, flush=True)
    def rotate(self, delta): print(delta, flush=True)
    def key(self, code, down): print(code, down, flush=True)
    def close(self): pass

def language_code(code): return "guest-" + code
"""


def line(child):
    if not select.select([child.stdout], [], [], 10)[0]:
        raise TimeoutError("no response from synthetic board")
    return child.stdout.readline().decode().strip()


def test_unsupported():
    indicator = runpy.run_path(str(SCRIPT))["GuestIndicator"]
    sent = []
    dial = SimpleNamespace(subs={}, send_cmd=lambda line: True,
                           _tel=lambda *args, **kwargs: sent.append(args))
    result = io.StringIO()
    with contextlib.redirect_stdout(result):
        indicator(None, traffic=True).request(True)
        traffic = indicator(dial, traffic=True)
        traffic.request(True)
        traffic.update()
        assert traffic.pending and not sent
        traffic.deadline = 0
        traffic.update()
        dial.subs[(0x40, 1)] = {0x450}
        traffic.update()
    assert result.getvalue().splitlines() == ["tp-", "tp-"]
    assert traffic.pending is None and not sent


def test(home):
    lab = home / "Library/Application Support/Chavder CIC Native/CIC-Lab"
    lab.mkdir(parents=True)
    api = lab.parent / "IDEmu/idemu"
    api.mkdir(parents=True)
    (api / "__init__.py").touch()
    (api / "cic.py").write_text(CONTROLLER)
    (api / "most.py").write_text("""
class MostCar:
    def __init__(self, _): pass
    def status_for(self, fb, inst, key):
        assert (fb, inst) == (0xd1, 2)
        return {0x430: bytes([3]), 0x432: bytes([0]), 0xc10: bytes([0,0,0,16])}[key]
""")
    cmd = [sys.executable, "-I", "-B", str(SCRIPT)]
    env = dict(os.environ, HOME=str(home))
    config = {}
    manifest = lab / "lab.json"
    for key, data in [("boot", b"test boot"), ("flash", b"test flash"), ("qemu", BOARD)]:
        path = lab / key
        path.write_bytes(data)
        config[key] = {"path": key, "sha256": hashlib.sha256(data).hexdigest()}
    (lab / "qemu").chmod(0o700)

    def rejected(expected):
        run = subprocess.run(cmd, env=env, input=b"", stdout=subprocess.PIPE, timeout=10)
        assert run.returncode and run.stdout.strip() == expected, run.stdout

    rejected(b"!FileNotFoundError")
    external = home / "other"
    external.write_bytes(b"test boot")
    (lab / "link").symlink_to(external)
    for name in (str(external), "../other", "link", "flash"):
        config["boot"]["path"] = name
        manifest.write_text(json.dumps(config))
        rejected(b"!ValueError")
    config["boot"]["path"] = "boot"
    manifest.write_text(json.dumps(config))

    with subprocess.Popen(cmd, stdin=subprocess.PIPE, stdout=subprocess.PIPE, env=env, bufsize=0) as child:
        try:
            work = Path(line(child))
            assert str(work).startswith("/private/tmp/chavder-cic-"), work
            assert [line(child) for _ in range(6)] == list("123456")
            assert (work / "nor.img").read_bytes() == b"temporary\n"
            assert (lab / "flash").read_bytes() == b"test flash"
            child.stdin.write(bytes([13, 14, 8]))
            assert [line(child) for _ in range(4)] == ["-1", "1", "8 True", "8 False"]
            for code, expected in ((20, "v124"), (21, "v138"), (26, "indicator 1"), (27, "indicator 0"), (28, "+power")):
                child.stdin.write(bytes([code]))
                assert line(child) == expected
            for code, language in enumerate(("en_GB", "es_ES", "fr_FR", "de_DE"), 60):
                child.stdin.write(bytes([code]))
                assert line(child) == "guest-" + language
                assert line(child) == f"lang{code}"
            for code, value in [(56, 1), (57, 0)]:
                child.stdin.write(bytes([code]))
                assert line(child) == f"traffic {value}"
                assert line(child) == f"tp{value}"
            child.stdin.close()
            assert child.wait(timeout=6) == 0
            assert not work.exists()
        finally:
            if child.poll() is None:
                child.terminate()


if __name__ == "__main__":
    test_unsupported()
    with tempfile.TemporaryDirectory() as directory:
        test(Path(directory))
    print("CIC lab input checks, isolated startup, controls and cleanup passed.")
