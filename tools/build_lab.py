"""Build the offline Linux runtime from separately obtained, trusted sources."""

import argparse
import hashlib
from pathlib import Path
import shutil
import subprocess
import tempfile
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
import run_lab

QEMU = "qemu-11.1.2.tar.xz"
SHA256 = "731b5681e4bb18be313231579b8efd0296c5b015fa36dc533874b639ba838016"
MODULES = "__init__ antaris catalog cic codegen gps hostos ipc mapsvc most runtime".split()


def context(dest, archive, board, idemu):
    """Only these build inputs ever reach the local Docker builder."""
    def copy(src, name):
        if not src.is_file() or src.is_symlink():
            raise ValueError(f"Expected regular file for {name}")
        target = dest / name
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(src, target)
        if name.endswith((".sh", ".py")):
            target.write_bytes(target.read_bytes().replace(b"\r\n", b"\n"))

    if archive.stat().st_size != 141815216:
        raise ValueError("Unexpected QEMU archive size")
    copy(archive, QEMU)
    if hashlib.sha256((dest / QEMU).read_bytes()).hexdigest() != SHA256:
        raise ValueError("Unexpected QEMU source digest")
    for item in ("build.sh", "cic.c", "cic.h", "cic_scif.c", "cic_soc.c", "cic_pci.c"):
        copy(board / item, "cic/" + item)
    for item in ["LICENSE", "NOTICE", "idemu/data/hmi_property_defaults.json"] + [
            f"idemu/{module}.py" for module in MODULES]:
        copy(idemu / item, "IDEmu/" + item)
    tools = Path(__file__).resolve().parent
    for name in ("cic_guest.py", "cic-lab.py", "cic_signals.py"):
        copy(tools / name, "tools/" + name)
    copy(tools / "Lab.Dockerfile", "Dockerfile")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--qemu", type=Path, required=True, help=QEMU)
    parser.add_argument("--idemu", type=Path, required=True, help="Trusted IDEmu v0.2.0 tree")
    parser.add_argument("--board", type=Path, help="Matching CIC board source directory")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory(prefix="cic-build-") as tmp:
        context(Path(tmp), args.qemu, args.board or args.idemu / "src/cic", args.idemu)
        subprocess.run(run_lab.docker() + ["build", "-t", run_lab.TAG, tmp], check=True)
    print("CIC runtime built. Keep this image and your guest inputs private.")


if __name__ == "__main__":
    main()
