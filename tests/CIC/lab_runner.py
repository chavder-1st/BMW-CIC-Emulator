"""Exercise the disposable lab with a synthetic board and controller."""

import hashlib
import json
import os
from pathlib import Path
import select
import subprocess
import sys
import tempfile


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
    def __init__(self, path, send): pass
    def register(self): self.configured = True
    def rotate(self, delta): print(delta, flush=True)
    def key(self, code, down): print(code, down, flush=True)
    def close(self): pass

def language_code(code): return 1
"""


def line(child):
    if not select.select([child.stdout], [], [], 10)[0]:
        raise TimeoutError("no response from synthetic board")
    return child.stdout.readline().decode().strip()


def test(home):
    lab = home / "Library/Application Support/Chavder CIC Native/CIC-Lab"
    lab.mkdir(parents=True)
    api = lab.parent / "IDEmu/idemu"
    api.mkdir(parents=True)
    (api / "__init__.py").touch()
    (api / "cic.py").write_text(CONTROLLER)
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
            child.stdin.close()
            assert child.wait(timeout=6) == 0
            assert not work.exists()
        finally:
            if child.poll() is None:
                child.terminate()


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as directory:
        test(Path(directory))
    print("CIC lab input checks, isolated startup, controls and cleanup passed.")
