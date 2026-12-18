# Chavder CIC menu preview

This page describes the separate 0.1 simulator. For the active build see [Chavder CIC Native](README.md).

[![macOS build and tests](https://github.com/chavder-1st/BMW-CIC-Emulator/actions/workflows/mac.yml/badge.svg?branch=main)](https://github.com/chavder-1st/BMW-CIC-Emulator/actions/workflows/mac.yml)

A native Mac simulator for the classic BMW CIC Professional menu. Start with a clean eight-item menu. Add your own extensions from a local folder or GitHub when you are ready to test.

**Development preview · v0.1.0-rc.2**
[Download for Apple silicon](https://github.com/chavder-1st/BMW-CIC-Emulator/releases/tag/v0.1.0-rc.2) · [Install from Terminal](docs/INSTALL-PREVIEW.md#terminal) · [Create a test app](docs/PLUGINS.md)

![Chavder CIC simulation of the main menu](assets/Screenshots/home.png)

## First launch

Use the scroll wheel or the up and down arrows to turn the controller. Press Return or the right arrow to select. Escape and the left arrow take you back. **M** returns to the main menu. The default language is German. Select **Einstellungen → Sprache** to switch to English.

- Press **D** and choose **External devices** to open the two-level media menu.
- Press **N** and choose **Version** to see a sample map information screen.
- Press **O** or right-click for **Options**. **Tab** toggles the developer panel with the virtual controller, steering wheel buttons, scenario controls, sensors and log.

![Media menu in the desktop simulator](assets/Screenshots/media.png)

## Test an extension

The application bundle contains **no installed extensions**. The two example manifests in this repository are optional. To try the event probe, select **Options → Add extension** and paste the following address.

```text
https://github.com/chavder-1st/BMW-CIC-Emulator/blob/main/examples/probe.json
```

Select **Fetch from GitHub**, then press Return to open the selected extension. Turn the controller to change pages. To remove it, select **Options → Remove extension**. See [the extension contract](docs/PLUGINS.md) for installing your own repository.

A repository must supply a compatible manifest. Import tests the declared pages and their behavior in this simulator. It cannot compile an arbitrary project or establish whether native head unit software will work.

## What runs here

| Target | Status |
| --- | --- |
| Apple silicon Mac | Native Swift and AppKit host. Deployment target macOS 13. See [measurements](docs/TESTING.md) for tested versions. |
| CIC HIGH display | Functional simulation with an 8∶3 viewport and a 5∶3 layout test. Original artwork and menus. |
| Application interface | Versioned JSON pages, input events, reload, suspension and controlled fault simulation. |
| Vehicle and phone | 15 scenarios, 11 synthetic signals, two profiles and simulated connection, parking and media states. No live data. |
| SH4, QNX, BMW firmware | No guest CPU or operating system, binary loader, hardware integration or vehicle installer. |
| Windows, Intel Mac and Linux | No tested package. |

The preview uses an ad hoc signature and has no Apple notarization. macOS may block a downloaded copy. See the [installation guide](docs/INSTALL-PREVIEW.md) or build from source. Local operation works offline. The optional GitHub import requests a single public manifest when initiated by the user.

## Build locally

Use an Apple silicon Mac with Xcode or a compatible Apple command line toolchain, including the macOS SDK, Swift, Make and iconutil.

```sh
git clone https://github.com/chavder-1st/BMW-CIC-Emulator.git
cd BMW-CIC-Emulator
make -f Makefile.preview doctor
make -f Makefile.preview check
make -f Makefile.preview run
```

| Command | Result |
| --- | --- |
| `make -f Makefile.preview app` | Assemble and sign `dist/Chavder CIC.app`. |
| `make -f Makefile.preview test` | Run domain, app and session tests with and without optimization. |
| `make -f Makefile.preview check` | Run tests, build the bundle and check metadata and shell syntax. |
| `make -f Makefile.preview review` | Open a native window, exercise the controls, save PNGs under `build/review/` and measure 300 updates. Requires a graphical login. |
| `make -f Makefile.preview package` | Build and verify the arm64 DMG and its SHA-256 file in `dist/`. |

[Controls and scenarios](docs/SIMULATOR.md) · [Application contract](docs/PLUGINS.md) · [Signals](docs/VEHICLE_DATA.md) · [Architecture](docs/ARCHITECTURE.md) · [Limitations](docs/KNOWN_LIMITATIONS.md) · [Roadmap](ROADMAP.md) · [Changes](CHANGELOG.md)

An independent community project by Chavder. No affiliation with or endorsement by BMW, Apple or Google. A source license has yet to be selected. See [notices](THIRD_PARTY_NOTICES.md), [contributing](CONTRIBUTING.md) and [security](SECURITY.md).
