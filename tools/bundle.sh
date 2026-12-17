#!/bin/sh
# Assemble outside sync-managed folders to keep Finder metadata out of the signature.
set -eu
stage=$(mktemp -d)
trap 'find "$stage" -depth -delete' EXIT
bundle="$stage/Chavder CIC.app"
contents="$bundle/Contents"
mkdir -p "$contents/MacOS" "$contents/Resources/Localization" dist
cp -X assets/Localization/de.json "$contents/Resources/Localization/"
cp -X build/ChavderCIC "$contents/MacOS/"
cp -X src/Desktop/Info.plist "$contents/"
cp -X build/Chavder.icns "$contents/Resources/"
codesign --force --sign - --timestamp=none "$bundle"
codesign --verify --strict --deep "$bundle"
if [ -d "dist/Chavder CIC.app/Contents/Resources/Examples" ]; then
    echo "Old output contains examples. Use a fresh dist directory." >&2
    exit 1
fi
ditto --norsrc "$bundle" "dist/Chavder CIC.app"
codesign --verify --deep "dist/Chavder CIC.app"
