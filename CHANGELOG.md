# Changelog

## Unreleased · CIC High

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
