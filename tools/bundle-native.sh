#!/bin/sh
set -eu
stage=$(mktemp -d)
trap 'find "$stage" -depth -delete' EXIT
name="Chavder CIC Native.app"
executable=CICNative
if [ "${1:-}" = lab ]; then
    name="Chavder CIC Lab.app"
    executable=CICLab
fi
bundle="$stage/$name"
mkdir -p "$bundle/Contents/MacOS" "$bundle/Contents/Resources" dist
cp -X "build/$executable" "$bundle/Contents/MacOS/"
cp -X build/CIC.icns "$bundle/Contents/Resources/"
cp -X src/CIC/Info.plist "$bundle/Contents/"
if [ "$executable" = CICLab ]; then
    cp -X tools/cic-lab.py tools/cic_signals.py "$bundle/Contents/Resources/"
    plist="$bundle/Contents/Info.plist"
    plutil -replace CFBundleName -string "Chavder CIC Lab" "$plist"
    plutil -replace CFBundleIdentifier -string studio.chavder.cic.lab "$plist"
    plutil -replace CFBundleExecutable -string "$executable" "$plist"
fi
codesign --force --sign - --timestamp=none "$bundle"
codesign --verify --strict --deep "$bundle"
ditto --norsrc "$bundle" "dist/$name"
# Synced folders may attach FinderInfo to the outer bundle after copying.
# Compare the payload to the strict-verified stage and verify its signature again.
diff -qr "$bundle" "dist/$name"
codesign --verify --deep "dist/$name"
