#!/bin/sh
# Optional argument: local directory containing the DMG and its SHA256SUMS.
set -eu
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
export LC_ALL=C
tag=v0.1.0-rc.2
base="https://github.com/chavder-1st/BMW-CIC-Emulator/releases/download/$tag"
asset="Chavder-CIC-macOS-arm64.dmg"
app="Chavder CIC.app"

install_error() {
    printf '%s\n' "$1" >&2
    exit 1
}

[ "$#" -le 1 ] || install_error "Usage: install.sh [local-release-directory]"
[ "$(id -u)" -ne 0 ] || install_error "Run as your regular user without sudo."
[ "$(uname -s)" = Darwin ] && [ "$(sysctl -n hw.optional.arm64)" = 1 ] || install_error "Requires Apple silicon."
version=$(sw_vers -productVersion)
[ "${version%%.*}" -ge 13 ] || install_error "Requires macOS 13 or later."
case "${HOME:-}" in /*) ;; *) install_error "Expected an absolute home directory." ;; esac
apps="$HOME/Applications"
target="$apps/$app"
[ ! -e "$target" ] && [ ! -L "$target" ] || install_error "An app already exists at $target. Move it aside first."

work=$(mktemp -d "${TMPDIR:-/tmp}/chavder-install.XXXXXXXX")
mountpoint="$work/volume"
mounted=no
stage=
install_cleanup() {
    if [ -n "$stage" ]; then find "$stage" -depth -delete; fi
    if [ "$mounted" = yes ] && ! hdiutil detach -quiet "$mountpoint"; then
        printf 'Please eject the volume at %s. Temporary files retained.\n' "$mountpoint" >&2
        return
    fi
    find -x "$work" -depth -delete
}
trap install_cleanup EXIT
trap 'exit 1' HUP INT TERM

for name in "$asset" SHA256SUMS; do
    if [ "$#" -eq 1 ]; then
        [ -d "$1" ] && [ -f "$1/$name" ] || install_error "Missing release file $name."
        ditto --extattr --qtn "$1/$name" "$work/$name"
    else
        curl --disable --fail --location --silent --show-error --proto '=https' --proto-redir '=https' \
            --connect-timeout 15 --max-time 180 --retry 2 --output "$work/$name" "$base/$name"
    fi
done

# Compare only the expected filename. Never interpret paths supplied by the checksum file.
(cd "$work" && shasum -a 256 "$asset" > actual)
cmp -s "$work/actual" "$work/SHA256SUMS" || install_error "SHA-256 check failed."
mkdir "$mountpoint"
hdiutil attach -quiet -readonly -nobrowse -noautoopen -mountpoint "$mountpoint" "$work/$asset"
mounted=yes
bundle="$mountpoint/$app"
[ -d "$bundle" ] && [ ! -L "$bundle" ] || install_error "Missing app bundle."
[ -z "$(find "$bundle" -type l -print)" ] || install_error "Unexpected link inside the app."
plist="$bundle/Contents/Info.plist"
[ "$(plutil -extract CFBundleIdentifier raw "$plist")" = studio.chavder.cic ] || install_error "Unexpected bundle ID."
[ "$(plutil -extract CFBundleShortVersionString raw "$plist")" = 0.1.0 ] && \
[ "$(plutil -extract CFBundleVersion raw "$plist")" = 2 ] || install_error "Unexpected build version."
binary=$(plutil -extract CFBundleExecutable raw "$plist")
case "$binary" in ''|*/*|.|..) install_error "Invalid executable name." ;; esac
case "$(file -b "$bundle/Contents/MacOS/$binary")" in
    "Mach-O 64-bit executable arm64"|"Mach-O 64-bit executable arm64 "*) ;;
    *) install_error "Expected an arm64-only executable." ;;
esac
codesign --verify --strict --deep -R='identifier "studio.chavder.cic"' "$bundle"

# Stage on the destination volume. Keep the final name free until copying and verification finish.
mkdir -p "$apps"
stage=$(mktemp -d "$apps/.chavder-stage.XXXXXXXX")
ditto --extattr --qtn "$bundle" "$stage/$app"
codesign --verify --strict --deep -R='identifier "studio.chavder.cic"' "$stage/$app"
mv -n "$stage/$app" "$apps/"
[ ! -e "$stage/$app" ] || install_error "Destination already exists. No app replaced."
printf 'Installed %s at %s\n' "$tag" "$target"
printf '%s\n' "This preview is ad hoc signed. It has no Developer ID or notarization."
