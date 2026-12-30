"""Bundle the Apple silicon desktop and relocate its Homebrew libraries."""
import os
from pathlib import Path
import plistlib
import re
import shutil
import subprocess
import sys


# Reject unreviewed libraries instead of silently redistributing new dependencies.
LICENSES = {
    "sdl2-compat": "LICENSE.txt",
    "sdl3": "LICENSE.txt",
    "brotli": "LICENSE",
    "libpng": "LICENSE",
    "freetype": "LICENSE.TXT",
    "json-c": "COPYING",
}
SYSTEM = ("/usr/lib/", "/System/Library/")
CELLAR = Path("/opt/homebrew/Cellar")


def output(*args):
    return subprocess.check_output(args, text=True).strip()


def links(binary):
    lines = output("otool", "-L", binary).splitlines()
    # The first entry in a dylib is its own install name.
    return [line.strip().split(" (compatibility version")[0]
            for line in lines[2 if binary.suffix == ".dylib" else 1:]]


def relocate(contents):
    executable = contents / "MacOS/chavder-cic"
    frameworks = contents / "Frameworks"
    notices = contents / "Resources/licenses"
    frameworks.mkdir()
    notices.mkdir()
    libraries = {}
    pending = [(Path("build/desktop/chavder-cic"), executable)]
    minimum = (15, 0)

    def include(path):
        source = path.resolve(strict=True)
        formula, version, folder, _ = source.relative_to(CELLAR).parts
        if folder != "lib" or formula not in LICENSES or path.suffix != ".dylib":
            raise ValueError(f"Unexpected library: {path}")
        if path.name in libraries:
            if libraries[path.name] != source:
                raise ValueError(f"Conflicting libraries: {path.name}")
            return
        libraries[path.name] = source
        pending.append((source, frameworks / path.name))
        license_file = CELLAR / formula / version / LICENSES[formula]
        shutil.copyfile(license_file, notices / f"{formula}-{version}.txt")
        if formula == "sdl2-compat":
            # SDL2 compatibility loads SDL3 with dlopen("@loader_path/libSDL3.dylib").
            include(Path("/opt/homebrew/opt/sdl3/lib/libSDL3.dylib"))

    while pending:
        source, binary = pending.pop()
        if output("lipo", "-archs", source) != "arm64":
            raise ValueError(f"Expected an arm64 build: {source}")
        shutil.copyfile(source, binary)
        binary.chmod(0o755)
        commands = output("otool", "-l", binary)
        target = re.search(r"\bminos ([\d.]+)", commands).group(1)
        minimum = max(minimum, tuple(map(int, target.split("."))))
        changes = []
        for rpath in re.findall(r"\bpath (.+) \(offset \d+\)", commands):
            changes.extend(["-delete_rpath", rpath])
        prefix = "@loader_path/"
        if binary == executable:
            prefix += "../Frameworks/"
        else:
            changes.extend(["-id", prefix + binary.name])
        for link in links(binary):
            if link.startswith(SYSTEM):
                continue
            path = Path(link)
            if path.parent.as_posix() in ("@rpath", "@loader_path"):
                path = source.parent / path.name
            include(path)
            changes.extend(["-change", link, prefix + path.name])
        subprocess.run(["install_name_tool", *changes, binary], check=True)
        if "LC_RPATH" in output("otool", "-l", binary):
            raise ValueError(f"Unexpected run path in {binary}")
        if binary != executable:
            subprocess.run(["codesign", "--force", "--sign", "-", "--timestamp=none",
                            binary], check=True)

    for binary in [executable, *frameworks.iterdir()]:
        for link in links(binary):
            if link.startswith(SYSTEM):
                continue
            target = Path(link.replace("@loader_path/", str(binary.parent) + "/", 1))
            if not link.startswith("@loader_path/") or target.resolve(strict=True).parent != frameworks:
                raise ValueError(f"Unresolved bundled dependency: {link}")
    (notices / "README.txt").write_text(
        "This software is based in part on the work of the FreeType Team "
        "(https://freetype.org/). FreeType is used under the FreeType License.\n"
        "The bundled libraries have been relocated for use within this application.\n")
    print("Bundled libraries:", ", ".join(sorted(libraries)))
    return ".".join(map(str, minimum))


def main():
    contents = Path(sys.argv[1]).resolve(strict=True)
    version = re.search(r"project\(ChavderCIC VERSION ([\d.]+)", Path("CMakeLists.txt").read_text())
    minimum = relocate(contents)
    print("Minimum macOS version:", minimum)
    if os.getenv("GITHUB_ACTIONS") and minimum != "15.0":
        raise ValueError("Build the release with macOS 15 compatible dependencies")
    info = dict(CFBundleName="Chavder CIC Desktop", CFBundleExecutable="chavder-cic",
                CFBundleIdentifier="studio.chavder.cic.desktop", CFBundleIconFile="CIC.icns",
                CFBundlePackageType="APPL", CFBundleShortVersionString=version.group(1),
                CFBundleVersion="6", LSMinimumSystemVersion=minimum,
                NSHighResolutionCapable=True, NSPrincipalClass="NSApplication")
    (contents / "Info.plist").write_bytes(plistlib.dumps(info))


if __name__ == "__main__":
    main()
