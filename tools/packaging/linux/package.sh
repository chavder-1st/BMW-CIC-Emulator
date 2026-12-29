#!/usr/bin/env bash
# Run from the repository root on Ubuntu 24.04 x86_64 after CMake and CTest.
set -euo pipefail
export LC_ALL=C
test "$(uname -m)" = x86_64
files=tools/packaging/linux
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
app=$work/AppDir
share=$app/usr/share
docs=$share/doc/chavder-cic
licenses=$docs/licenses
image=$work/Chavder-CIC-Linux-x86_64.AppImage
mkdir -p "$app/usr/bin" "$app/usr/lib" "$share/fonts" "$licenses"
install -m 755 build/desktop/chavder-cic "$app/usr/bin/"
install -m 755 "$files/AppRun" "$app/"
desktop-file-validate "$files/chavder-cic.desktop"
install -m 644 "$files/chavder-cic.desktop" "$app/"
install -m 644 assets/CIC.png "$app/chavder-cic.png"
ln -s chavder-cic.png "$app/.DirIcon"
cp docs/{INSTALL,DESKTOP,PORTABLE-LAB,UPDATES}.md SECURITY.md THIRD_PARTY_NOTICES.md "$docs/"

# Bundle the resolved SONAMEs and their Ubuntu copyright and source records.
# Keep the dynamic loader and the matching glibc family on the host.
copy_dependency() {
    local src=$1 dest=$2 path owner package version source revision
    path=$(realpath "$src")
    owner=$(dpkg-query -S "$path" 2>/dev/null || dpkg-query -S "${path#/usr}")
    owner=${owner%%: /*}
    read -r package version source revision < <(
        dpkg-query -W -f='${Package} ${Version} ${source:Package} ${source:Version}\n' "$owner"
    )
    if [[ "$package" == libc6 ]]; then return; fi
    install -m 644 "$path" "$dest"
    install -m 644 "/usr/share/doc/$package/copyright" "$licenses/$package.txt"
    printf '%s  %s  %s  https://launchpad.net/ubuntu/+source/%s/%s\n' \
        "${dest##*/}" "$package" "$version" "$source" "$revision" >> "$licenses/ubuntu-sources.txt"
}

ldd "$app/usr/bin/chavder-cic" > "$work/deps"
if grep 'not found' "$work/deps"; then exit 1; fi
while read -r soname lib; do
    copy_dependency "$lib" "$app/usr/lib/$soname"
done < <(awk '$2 == "=>" && $3 ~ /^\// {print $1, $3}' "$work/deps")
for font in DejaVuSans{,-Bold}.ttf; do
    copy_dependency "/usr/share/fonts/truetype/dejavu/$font" "$share/fonts/$font"
done
cp -Lr /usr/share/common-licenses "$licenses/"

# Upstream SquashFS AppImage runtime with automatic extraction on hosts without FUSE.
fetch() {
    curl -q --fail --silent --show-error --location --retry 3 --max-time 90 \
        --proto '=https' --proto-redir '=https' --output "$2" "$1"
    echo "$3  $2" | sha256sum --check -
}
fetch https://github.com/VHSgunzo/uruntime/releases/download/v0.8.5/uruntime-appimage-squashfs-lite-x86_64 \
    "$work/runtime" 95fcae18298788ee08e8fc29c4e33ac85dcd2b01fb631dda33d60b8ab8e5b4a5
fetch https://raw.githubusercontent.com/VHSgunzo/uruntime/v0.8.5/LICENSE \
    "$licenses/uruntime.txt" c4b670b0607ef626e670733093c9e4304b3bacc5076742de826d45f83e12e9d3
mksquashfs "$app" "$work/payload" -noappend -all-root -no-xattrs -no-progress -comp zstd
cat "$work/runtime" "$work/payload" > "$image"
chmod 755 "$image"
# The runtime's default FUSE fallback applies to images up to 350 MiB.
test "$(stat -c %s "$image")" -lt $((350 * 1024 * 1024))
test "$("$image" --appimage-offset)" = "$(stat -c %s "$work/runtime")"

# Exercise the packaged SDL window on X11, then use a clean, offline system
# with no FUSE device, desktop libraries or installed fonts.
(
    cd "$work"
    CHAVDER_CIC_OFFLINE=1 SDL_VIDEODRIVER=x11 xvfb-run -a "$image" --self-test
    test -s cic-demo.png
)
docker run --rm --network none --read-only --cap-drop ALL --security-opt no-new-privileges \
    --user 65534:65534 --tmpfs /tmp:rw,exec,nosuid,nodev,size=256m --workdir /tmp \
    --mount "type=bind,src=$image,dst=/CIC.AppImage,readonly" \
    -e HOME=/tmp -e CHAVDER_CIC_OFFLINE=1 -e SDL_VIDEODRIVER=dummy \
    ubuntu:24.04@sha256:2cdbdced2e493da98397988c0b9d4da21e8d4e4294a9bda51ee17d2df95e246a \
    sh -ec 'test ! -e /dev/fuse; /CIC.AppImage --self-test; test -s cic-demo.png'

mkdir -p dist
install -m 755 "$image" dist/
sha256sum "dist/${image##*/}"
