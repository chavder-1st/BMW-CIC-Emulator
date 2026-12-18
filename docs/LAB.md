# Offline CIC Lab

**Chavder CIC Lab** runs a prepared CIC High guest directly on a Mac. Use it when you already have compatible, authorized emulator inputs and a matching board. The [standard host](../README.md#connect-a-guest) uses the separate IDEmu service. Lab does not use a server, import raw dumps, register guests in IDEmu or write vehicle software.

For Windows and Linux, see [Portable CIC Lab](PORTABLE-LAB.md). The Mac host checks for [update notices](UPDATES.md) before launching the isolated guest. Set `CHAVDER_CIC_OFFLINE=1` to skip this request.

## Local setup

Build the app with `make lab`. Keep all runtime files and the manifest outside the checkout. The paths below are relative to `~/Library/Application Support/Chavder CIC Native/`.

| Path | Local dependency |
| --- | --- |
| `IDEmu/idemu/cic.py` | A trusted, separately installed IDEmu tree with its Python dependencies and the VirtualZBE controller interface |
| `CIC-Lab/lab.json` | Your private list of local paths and SHA-256 digests |
| `CIC-Lab/board/qemu-system-sh4` | Example location for your trusted QEMU executable with the CIC machine, framebuffer and controller support |
| `CIC-Lab/guest/ifs.bin` | Example location for a compatible, emulator-ready boot image |
| `CIC-Lab/guest/flash.img` | Example location for the matching virtual flash image |

The executable must run from a temporary directory with its libraries available independently. Check compatibility with the 384 MiB CIC machine and IDEmu's controller interface first. The helper uses Homebrew Python 3.13 on Apple silicon when available and otherwise tries `/usr/bin/python3`. Use Python 3.9 or later with the dependencies required by your IDEmu version. The macOS sandbox utility must be available.

Edit this example locally. Replace all three placeholders with verified, lowercase, 64-character SHA-256 digests. You can compare the files against your trusted records with `shasum -a 256`. A digest checks for changes and does not establish who supplied an executable.

```json
{
  "qemu":  {"path": "board/qemu-system-sh4", "sha256": "<digest>"},
  "boot":  {"path": "guest/ifs.bin",         "sha256": "<digest>"},
  "flash": {"path": "guest/flash.img",       "sha256": "<digest>"}
}
```

All three paths must resolve inside `CIC-Lab`. The loader accepts regular files up to 192 MiB each. Keep this directory private. Never commit the manifest, images, logs or captures.

## Run and restart

Open `dist/Chavder CIC Lab.app`. Opening this app starts a guest immediately. The launcher checks disposable copies against the manifest, disables guest networking and uses private Unix sockets for controller traffic. The window shows startup stages. Wait for **iDrive ready** and the guest display. Use the same [controls](../README.md#connect-a-guest) as the standard host.

**Restart** discards the working copy and starts from the original inputs again. Quitting signals the launcher to stop the guest and remove its working directory. Startup times out after five minutes. If the guest stops, check the manifest, the Python runtime, the board and the two prepared images. The guest supplies the menus. Missing peripheral devices, storage and vehicle services can limit the available options.

## Guest display

After iDrive is ready, use the footer to request English, Spanish, French or German from the guest. The selected language resets to German on restart. The TP button requests the traffic programme icon from a compatible virtual radio. A dash means the request was unavailable or timed out. These controls reflect requests, so check the guest itself to confirm a change. There is no live radio reception.

Press Command + S to save the guest image as a 1280 × 480 PNG. Shift + Command + F or a double-click on the display switches to a display-only view. Press Esc to return. Keep screenshots outside the checkout.

## Local instruments

The lab window keeps the guest display above a separate test panel. Each tab has a different scope.

| Tab | What to try | What the result means |
| --- | --- | --- |
| Navigation | Pause the test route, disable GPS and restore it | A synthetic receiver supplies a loop at 36 km/h over the guest's first virtual serial port. The last fix comes from a CIC driver message. A position fix alone does not provide a map or route guidance. |
| Vehicle | Select 12.4 or 13.8 V, then try **Simulate ignition** | The voltage is a set point sent to the emulator. The ignition button sends synthetic power states to a subscribed virtual controller. No physical battery or ignition is involved. |
| Phone | Pair the demo device, simulate a call, accept or decline, then hang up | A local state machine exercises call controls and elapsed time. It does not pair a real phone, access contacts or transport audio. |
| ConnectedDrive | Run the service test and wait two ticks | A simulated service answers locally. When the guest subscribes to the virtual mailbox, the lab requests its envelope indicator. Reset clears it. No message goes to BMW and no appointment is created. |
| CarPlay | Check for a USB iPhone and Apple's Device Hub in the standard Xcode location | The Mac checks for the prerequisites of a separate Apple device test. The lab does not receive or display CarPlay. No identifiers are retained. |

For the vehicle menus, wait for **iDrive ready** and the guest main menu. Select **Vehicle → Simulate ignition**. The display can go dark for about 20 seconds. Wait 20–30 seconds and press **M** or **MENU**. Look for enabled **Vehicle info** and **Settings** entries. An open trip computer can still show dashes when sensor inputs are missing. Restart to return to the initial state.

The serial input uses the external IDEmu GPS and ANTARIS modules with the TCP source disabled. It starts with a fictional route and never reads the Mac's location. The receiver can restart or lose its fix. The last reported fix and the position generated by the lab are separate signals. If these modules are absent, the lab can still start a compatible guest without the GPS feed.

The phone and service controls operate independently from the guest. The upper NAV and TEL keys continue to send normal controller input. A lab tab never draws over the guest display.

The automated tests use a synthetic serial peer, a fake GPS source and deterministic phone and service transitions. The graphical review uses synthetic diagnostics and does not enumerate USB devices.

## Verification

Run `make check` for synthetic launch, cleanup, input and frame tests. Run `make review` for English and German window captures. Neither command needs a private guest. No real guest image or board binary is distributed. See the [third-party notices](../THIRD_PARTY_NOTICES.md) before installing external components.
