#!/bin/sh
# Run from the repository root after testing the macOS Release build.
set -eu
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
asset=Chavder-CIC-macOS-ARM64.dmg
name='Chavder CIC Desktop'
stage=$(mktemp -d)
image="$stage/image"
app="$image/$name.app"
volume="$stage/mount"
mounted=no
cleanup() {
    if [ "$mounted" = yes ]; then
        hdiutil detach -quiet "$volume" || return 1
    fi
    find "$stage" -depth -delete
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM

mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$volume" dist
make build/CIC.icns
cp -X build/CIC.icns "$app/Contents/Resources/"
python3 -IB tools/packaging/macos/bundle.py "$app/Contents"
plutil -lint "$app/Contents/Info.plist"
codesign --force --sign - --timestamp=none "$app"
codesign --verify --strict --deep "$app"
ln -s /Applications "$image/Applications"
hdiutil create -quiet -fs HFS+ -format UDZO -volname "$name" -srcfolder "$image" "$stage/$asset"
hdiutil verify -quiet "$stage/$asset"
hdiutil attach -quiet -readonly -nobrowse -mountpoint "$volume" "$stage/$asset"
mounted=yes
test "$(readlink "$volume/Applications")" = /Applications
codesign --verify --strict --deep -R='identifier "studio.chavder.cic.desktop"' "$volume/$name.app"
# Check dlopen dependencies as well as static references on the read-only disk.
mkdir "$stage/test"
if ! (cd "$stage/test" && CHAVDER_CIC_OFFLINE=1 SDL_VIDEODRIVER=dummy DYLD_PRINT_LIBRARIES=1 \
    "$volume/$name.app/Contents/MacOS/chavder-cic" --self-test) 2>"$stage/loaded.log"; then
    tail -30 "$stage/loaded.log" >&2
    exit 1
fi
grep -F '/Contents/Frameworks/libSDL3.dylib' "$stage/loaded.log"
if grep -E '/opt/homebrew/|/usr/local/' "$stage/loaded.log"; then
    echo 'Detected an external library during the disk image test.' >&2
    exit 1
fi
hdiutil detach -quiet "$volume"
mounted=no
mv "$stage/$asset" "dist/$asset"
shasum -a 256 "dist/$asset"
