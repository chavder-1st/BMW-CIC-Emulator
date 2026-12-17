#!/bin/sh
# Package the prebuilt release app without changing its signature.
set -eu
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
cd "$(dirname "$0")/../dist"
app="Chavder CIC.app"
asset="Chavder-CIC-macOS-arm64.dmg"
plist="$app/Contents/Info.plist"

package_error() {
    printf '%s\n' "$1" >&2
    exit 1
}

[ -d "$app" ] && [ ! -L "$app" ] || package_error "Build the app first."
[ "$(plutil -extract CFBundleIdentifier raw "$plist")" = studio.chavder.cic ] || package_error "Unexpected bundle ID."
[ "$(plutil -extract CFBundleShortVersionString raw "$plist")" = 0.1.0 ] && \
[ "$(plutil -extract CFBundleVersion raw "$plist")" = 2 ] || package_error "Unexpected build version."
[ -z "$(find "$app" -type l -print)" ] || package_error "Unexpected link inside the app."
binary=$(plutil -extract CFBundleExecutable raw "$plist")
case "$binary" in ''|*/*|.|..) package_error "Invalid executable name." ;; esac
[ "$(lipo -archs "$app/Contents/MacOS/$binary")" = arm64 ] || package_error "Expected an arm64-only build."

stage=$(mktemp -d)
trap 'find "$stage" -depth -delete' EXIT
trap 'exit 1' HUP INT TERM
mkdir "$stage/image"
ditto --norsrc "$app" "$stage/image/$app"
codesign --verify --strict --deep -R='identifier "studio.chavder.cic"' "$stage/image/$app"
ln -s /Applications "$stage/image/Applications"
hdiutil create -quiet -fs HFS+ -format UDZO -volname "Chavder CIC" \
    -srcfolder "$stage/image" "$stage/$asset"
hdiutil verify -quiet "$stage/$asset"
(cd "$stage" && shasum -a 256 "$asset" > SHA256SUMS)
mv "$stage/$asset" "$stage/SHA256SUMS" .
cat SHA256SUMS
