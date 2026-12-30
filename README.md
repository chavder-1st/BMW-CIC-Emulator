# Chavder CIC

[![Desktop](https://github.com/chavder-1st/BMW-CIC-Emulator/actions/workflows/desktop.yml/badge.svg)](https://github.com/chavder-1st/BMW-CIC-Emulator/actions/workflows/desktop.yml)

## Download Chavder CIC Desktop 0.3.1

| System | Direct download |
| --- | --- |
| Windows x64 | [Windows Setup (.exe)](https://github.com/chavder-1st/BMW-CIC-Emulator/releases/download/v0.3.1/Chavder-CIC-Setup.exe) |
| macOS 15 or later · Apple silicon | [macOS disk image (.dmg)](https://github.com/chavder-1st/BMW-CIC-Emulator/releases/download/v0.3.1/Chavder-CIC-macOS-ARM64.dmg) |
| Ubuntu 24.04 x64 | [Linux AppImage](https://github.com/chavder-1st/BMW-CIC-Emulator/releases/download/v0.3.1/Chavder-CIC-Linux-x86_64.AppImage) |

No sign-in or separate runtime installation is needed for the demo. Run Setup on Windows, drag the Mac app to Applications, or mark the Linux AppImage as executable and open it.

[Installation guide](docs/INSTALL.md) · [SHA-256 checksums](https://github.com/chavder-1st/BMW-CIC-Emulator/releases/download/v0.3.1/SHA256SUMS) · [Release notes](https://github.com/chavder-1st/BMW-CIC-Emulator/releases/tag/v0.3.1)

The interactive demo runs without BMW firmware. See the [desktop guide](docs/DESKTOP.md) for iDrive controls, full screen, PNG export, local IDEmu connections and building from source.

For an original CIC High display on Windows or Linux, use the [portable lab](docs/PORTABLE-LAB.md). It starts an isolated Linux board on your computer and sends the guest display to the native window. Bring your own compatible images and board sources.

[Security and private reporting](SECURITY.md) · [Startup update notices](docs/UPDATES.md) · [Mac lab](docs/LAB.md)

## F30 desktop preview on the development branch

The [source build](docs/DESKTOP.md#build-from-source) starts in an independent F30 330d (2012) CIC HIGH simulation. The published 0.3.1 downloads above still contain the earlier demo. Open **Vehicle information → Vehicle profile** for the [profile and reference version](docs/DESKTOP.md#f30-test-profile). Drag the dial rim or scroll to select a row, then click **OK**. The graphics and trip data are synthetic.

![Development build showing the German offline menu with Navigation selected](docs/desktop-demo.png)

## Native macOS host

A macOS host for **CIC High**. The C++17 client connects to a local [IDEmu](https://github.com/herrbimmer/IDEmu) process. The guest supplies the display and handles iDrive input. The window uses Objective-C++ and AppKit. The native build has no Swift target.

**Development build.** You can test controller input offline without firmware. The guest display requires a prepared CIC environment in IDEmu or compatible local inputs for the [offline lab](docs/LAB.md). No BMW software, QNX image, IDEmu binary or QEMU executable is included. This project does not connect to a car.

## Build and run on macOS

On macOS with the Apple command line tools and Python 3 for the test fixture, run the following in the repository root. The deployment target is macOS 13. Development testing is on Apple silicon.

```sh
make check
make run
```

Open **Test controls** (**Tastentest**) to check buttons and the rotary dial locally. The orange tick follows the rotary position. This mode does not contact IDEmu. The new app lives in `dist/Chavder CIC Native.app` and uses its own bundle identifier.

## Connect a guest

1. Use a separate, trusted [IDEmu installation](https://github.com/herrbimmer/IDEmu/releases/tag/v0.2.0) with its dependencies. The automatic launcher looks for the extracted project root at `~/Library/Application Support/Chavder CIC Native/IDEmu/`. The directory should contain `idemu/__main__.py`. Keep IDEmu and all environment files outside this repository.
2. Choose **Connect**. The app first checks the local service. When the port is closed it starts the installation above, if present, with no browser window. Alternatively, start IDEmu separately with `python3 -m idemu gui --no-browser --port 8765` from its directory. The standalone `run` command does not start the HTTP service.
3. A green service status confirms the local connection. If no guest is ready, select **Open IDEmu** to configure your own authorized CIC High packages and build the environment. Return to the app and choose **Check again**.
4. The app attaches to a running CIC. If IDEmu is idle, select a ready CIC and choose **Start CIC**. Another running platform blocks the connection. **Disconnect** leaves the guest running. Quitting the host stops the service it started. Independently launched services stay running.

| Action | Controls |
| --- | --- |
| Rotate | Scroll, ↑ / ↓ or the − / + buttons |
| Select | Return or OK |
| Tilt | ← / → or Shift with ↑ / ↓ |
| Menu, back, options | M, Esc, O |
| Media, radio, phone, navigation | D, R, T, N |
| Save display | Command + S when a guest frame is available |
| Display only | Shift + Command + F or double-click the display. Esc to leave. |

## Start an isolated guest

Run `make lab` to build `dist/Chavder CIC Lab.app`. This separate app reads a private manifest and boots a disposable working copy using an external CIC machine. It shares the native window and controls with the standard host. See [local setup and requirements](docs/LAB.md). The [test panel](docs/LAB.md#local-instruments) keeps GPS and power inputs, phone and service simulations, and the Mac device check separate from the guest screen.

## Verification

| Command | What it checks |
| --- | --- |
| `make check` | Synthetic API, service, lab, frame and loader tests, both app builds, signing and linked libraries |
| `make review` | German and English window layouts, input test, guest selection and synthetic RGB display. Requires a graphical login. |
| `./build/CICNative --check` | Read-only check of the local IDEmu service. Zero ready environments is a valid result. |
| `make smoke CIC_QEMU=/absolute/path/to/bin/qemu-system-sh4` | Execute a small SH-4 program on an external QEMU with the CIC machine model. Synthetic RAM only. |

Read the [native architecture and test boundaries](docs/NATIVE.md) and [roadmap](ROADMAP.md). The [earlier menu simulator](PREVIEW.md) remains available separately. Its downloadable disk image, extensions and screenshots belong to that preview.

Independent community project. See [third-party notices](THIRD_PARTY_NOTICES.md) and [contribution guidelines](CONTRIBUTING.md).
