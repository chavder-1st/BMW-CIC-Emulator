"""Audit ELF imports, including the AppImage runtime, against the Jammy baseline."""

from pathlib import Path
import re
import subprocess
import sys


def versions(path):
    report = subprocess.check_output(["readelf", "-WV", path], text=True)
    sections = {"needs": set(), "definition": set()}
    section = None
    for line in report.splitlines():
        if line.startswith("Version "):
            section = sections.get(line.split()[1])
        if section is not None and "Name: " in line:
            section.add(line.split("Name: ")[1].split()[0])
    return sections["needs"], sections["definition"]


def number(name):
    return tuple(map(int, name.split("_")[1].split(".")))


def peak(names, prefix):
    return max((n for n in names if re.fullmatch(prefix + r"_[0-9.]+", n)),
               key=number, default="-")


image, root = map(Path, sys.argv[1:])
provided = versions(root / "usr/lib/libstdc++.so.6")[1]
required = set()
errors = []
count = 0
for path in [image, *sorted(root.rglob("*"))]:
    if not path.is_file() or path.is_symlink():
        continue
    with path.open("rb") as stream:
        if stream.read(4) != b"\x7fELF":
            continue
    needs, _ = versions(path)
    count += 1
    required.update(needs)
    print(path.name, peak(needs, "GLIBC"), peak(needs, "GLIBCXX"))
    for name in sorted(needs):
        if name.startswith("GLIBC_") and (
                not re.fullmatch(r"GLIBC_[0-9.]+", name) or number(name) > (2, 35)):
            errors.append(f"{path.name} requires {name} outside Ubuntu 22.04")
        if name.startswith(("GLIBCXX_", "CXXABI_")) and name not in provided:
            errors.append(f"{path.name} requires {name} missing from bundled libstdc++")

print(count, "ELFs, highest imports", peak(required, "GLIBC"), peak(required, "GLIBCXX"),
      "bundled libstdc++ provides through", peak(provided, "GLIBCXX"))
if not all(peak(required, prefix) != "-" for prefix in ("GLIBC", "GLIBCXX")):
    sys.exit("Could not verify the required ELF versions")
if errors:
    sys.exit("\n".join(errors))
