# Install the older Chavder CIC preview on macOS

This guide covers the **v0.1.0-rc.2** preview for Apple silicon and macOS 13 or later. It runs locally on your Mac. It has no installation path to a vehicle.

The build has an ad hoc signature and lacks Developer ID signing and Apple notarization. macOS may block a downloaded copy. Check the source and build locally if you cannot open the preview. Keep Gatekeeper enabled. See [Apple's distribution guide](https://developer.apple.com/macos/distribution/).

## Finder

1. Open the [release page](https://github.com/chavder-1st/BMW-CIC-Emulator/releases/tag/v0.1.0-rc.2). Download `Chavder-CIC-macOS-arm64.dmg` and `SHA256SUMS` to the same folder. If the assets are unavailable, run `make -f Makefile.preview app` from the repository root.
2. In Terminal, switch to that folder. Run `shasum -a 256 Chavder-CIC-macOS-arm64.dmg`. Compare the entire digest with the entry for that file in `SHA256SUMS`. Stop if they differ.
3. Open the disk image. Drag **Chavder CIC** to the Applications shortcut, or copy it to your personal `~/Applications` folder. Keep your previous copy if updating.
4. Eject the disk image and open the installed copy.

## Terminal

[Review the installer](../tools/install.sh) before running it. The following command downloads the script from the release tag into a temporary directory, checks its SHA-256 digest and then runs it. It requires the two release assets above.

```sh
(d=$(mktemp -d) && cd "$d" && /usr/bin/curl --disable --proto '=https' --proto-redir '=https' -fsSL https://raw.githubusercontent.com/chavder-1st/BMW-CIC-Emulator/v0.1.0-rc.2/tools/install.sh -o install.sh && test "$(/usr/bin/shasum -a 256 install.sh)" = '6831458023f91c8481fc99492aafb2ab0c5d8cf57dee27379046f4fdcfa16bb7  install.sh' && /bin/sh install.sh)
```

The installer uses the current account and refuses to replace an existing `~/Applications/Chavder CIC.app`. It checks the release digest before mounting the image read-only. It then verifies the bundle ID `studio.chavder.cic`, version 0.1.0, build 2, arm64 executable and code signature. It verifies the staged copy again and preserves quarantine metadata. The installer leaves the app closed.

Checksums from the same release detect corruption. Anyone controlling both files could change both. The ad hoc signature checks code integrity without identifying the publisher. Use only a release source you trust.

## Local package test

From the repository root, run `make -f Makefile.preview app` to build the preview. To package the prebuilt `dist/Chavder CIC.app`, run the following commands.

```sh
tools/package.sh
(cd dist && shasum -a 256 -c SHA256SUMS)
```

This creates a compressed read-only DMG with an Applications shortcut and a matching single-entry checksum file. Image metadata can vary between builds. Keep each checksum file with its own image.

To test the installer offline without touching your normal Applications folder, use a temporary home. The staged copy remains there for inspection.

```sh
test_home=$(mktemp -d) && HOME="$test_home" tools/install.sh dist
codesign --verify --strict --deep "$test_home/Applications/Chavder CIC.app"
```

To install that same local build for the current account, run `tools/install.sh dist`. To remove the app, quit it and move the installed bundle to the Trash. Moving the app leaves saved preferences alone.

For a new release, update the tag and expected versions, regenerate the script digest with `shasum -a 256 tools/install.sh` and test the command against the matching release assets.
