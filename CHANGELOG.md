# Changelog

## [0.3.2](https://github.com/chavder-1st/BMW-CIC-Emulator/releases/tag/v0.3.2) · Linux AppImage compatibility

- Fixed startup on Ubuntu 22.04 x64 by building the AppImage with libraries compatible with glibc 2.35.
- Added checks for required library versions, offline startup without FUSE, window display and keyboard capture on Ubuntu 22.04 and 24.04.
- The separate Linux tar.gz still targets Ubuntu 24.04.

## [0.3.1](https://github.com/chavder-1st/BMW-CIC-Emulator/releases/tag/v0.3.1) · Desktop installers

- Added Windows Setup with per-user shortcuts, a graphical executable and an uninstaller.
- Added an Apple silicon disk image with a self-contained app. Finder launches can save PNG captures in Pictures.
- Added an x86-64 Linux AppImage with bundled fonts, libraries and automatic extraction when FUSE is unavailable.
- Added installation and launch checks to the desktop workflow. The optional lab still needs separate inputs.

## [0.3.0](https://github.com/chavder-1st/BMW-CIC-Emulator/releases/tag/v0.3.0) · CIC High

### Desktop

- Published [direct downloads](docs/INSTALL.md#download) for Windows x64, Linux x64 and macOS on Apple silicon with [SHA-256 checksums](https://github.com/chavder-1st/BMW-CIC-Emulator/releases/download/v0.3.0/SHA256SUMS).
- Added a local Linux board launcher with binary display and controller pipes for the Windows, Linux and macOS desktop.
- Added manually gated startup notices, a fully offline switch and private security reporting.
- Added a portable C++17 desktop with an interactive synthetic demo, loopback IDEmu sessions, display-only mode and PNG capture. All three platforms passed the automated CMake tests.

### Native macOS host and lab

- Added guest display export and full screen in both macOS windows. The isolated lab can request four menu languages and simulate the traffic programme icon.
- Added synthetic GPS and power controls, local phone and service exercises, and a Mac USB readiness check to the lab window.
- Added a separate offline lab app with checksummed local inputs, a disposable guest, private controller sockets and a validated RGB reader.
- Connect can start a local IDEmu installation, wait for the service and identify missing CIC packages before guest setup.
- Added a C++17 IDEmu client with an Objective-C++ Mac window, a local controller test and guest RGB display.
- Added synthetic protocol checks and an optional SH-4 CPU and memory test for an external CIC machine.
- Kept the 0.1 simulator available through `Makefile.preview`.

## 0.1.0-rc.2

- Made display geometry explicit across Swift toolchains after a type inference error on the macOS 15 builder.
- Updated the package and installer to build 2. The first candidate has no downloadable disk image.

## 0.1.0-rc.1

- Added the native Apple silicon host with startup, eight-item menu, nested media and version views.
- Added opt-in developer tools, synthetic scenarios, sensor controls, log export and screenshot capture.
- Added the first JSON extension contract, persistent installation, optional GitHub import and offline tests.
- Added local build, disk image, verification and Terminal installation tools.
