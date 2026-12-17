#!/bin/sh
set -eu
stage=$(mktemp -d)
trap 'find "$stage" -depth -delete' EXIT
name="Chavder CIC Native.app"
bundle="$stage/$name"
mkdir -p "$bundle/Contents/MacOS" "$bundle/Contents/Resources" dist
cp -X build/CICNative "$bundle/Contents/MacOS/"
cp -X build/CIC.icns "$bundle/Contents/Resources/"
cp -X src/CIC/Info.plist "$bundle/Contents/"
codesign --force --sign - --timestamp=none "$bundle"
codesign --verify --strict --deep "$bundle"
ditto --norsrc "$bundle" "dist/$name"
# Synced folders may attach FinderInfo to the outer bundle after copying.
# Compare the payload to the strict-verified stage and verify its signature again.
diff -qr "$bundle" "dist/$name"
codesign --verify --deep "dist/$name"
