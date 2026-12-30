# Portable CIC Lab

Start a prepared CIC High guest on the same computer as the C++ desktop. The Windows window runs natively and uses Docker Desktop in Linux container mode. Linux uses a local Docker Engine. macOS can also use this path or the [native lab](https://github.com/chavder-1st/BMW-CIC-Emulator/blob/v0.3.2/docs/LAB.md). The demo, IDEmu connection and direct lab are separate modes.

The guest supplies the BMW menus and receives iDrive commands. Actual features depend on the images, board and available peripherals. Bring compatible, authorized emulator inputs. Public builds include no firmware, maps, IDEmu code, QEMU or prebuilt board. Never use these files to update a car.

## Start with a prepared runtime

1. Extract the full [portable archive](INSTALL.md#portable-archives) for your operating system, including the launcher and its support files. Install Python 3.9 or later and start a trusted **local** Docker engine running Linux containers. Use the same Docker context for setup and launch. The launcher rejects network endpoints and `DOCKER_HOST` overrides.
2. Build the runtime below or load your own trusted offline archive with `docker load -i cic-runtime.tar`. Check that `docker image inspect chavder-cic-lab:1` shows the expected local image. Keep the runtime private. Use a matching architecture for the Linux engine.
3. Put your private `CIC-Lab` directory beside the extracted executable, outside the repository. It must contain `lab.json` and the two files named in it. The launcher accepts the [Mac lab](https://github.com/chavder-1st/BMW-CIC-Emulator/blob/v0.3.2/docs/LAB.md) manifest and ignores its Mac executable. The portable board comes from the local Docker image.
4. On Windows double-click **Start-CIC.cmd**. On Linux or macOS run `./Start-CIC.sh`. Both accept a directory argument for a different lab location. Running the desktop executable by itself opens the demo.
5. Wait for the guest display and controller to become ready. Use the arrow keys, Enter, Esc and M. Press **I** to request simulated ignition and **P** to request the traffic programme indicator. The guest may take time to switch screens. Use **Ctrl+S** or **Command+S** to save private PNGs in `CIC-Lab/Captures`. Close the window to stop the disposable guest.

To force German controls on Windows run `py -3 -IB run_lab.py --desktop .\chavder-cic.exe --lab .\CIC-Lab --de`. On Linux use `python3 -IB run_lab.py --desktop ./chavder-cic --lab ./CIC-Lab --de`.

The two entries below require lowercase SHA-256 digests of the verified **emulator-ready** files. Each input must be a regular file inside the private directory, at most 192 MiB. A raw USB dump will not work.

```json
{
  "boot":  {"path": "guest/ifs.bin",   "sha256": "<64 hex characters>"},
  "flash": {"path": "guest/flash.img", "sha256": "<64 hex characters>"}
}
```

If `CIC-Lab/runtime.id` exists, it must contain the trusted Docker image ID, including the `sha256:` prefix. A mismatched image stops startup. Keep all private data outside source control and shared folders.

## Build a local runtime from source

Use a trusted [IDEmu v0.2.0](https://github.com/herrbimmer/IDEmu/tree/v0.2.0) source tree and [QEMU 11.1.2 source](https://download.qemu.org/qemu-11.1.2.tar.xz). The build uses IDEmu's board build script and controller modules. Review their licenses and [third-party notices](https://github.com/chavder-1st/BMW-CIC-Emulator/blob/v0.3.2/THIRD_PARTY_NOTICES.md). Use a board directory matching your guest. A machine named `cic` alone does not establish hardware compatibility.

Run this from the checkout with Python 3.9+ and Docker. Replace the three paths with your own. The first build requires internet access to obtain build dependencies. The helper assembles a temporary context with an explicit list of source files. Never add guest images to a Docker build context.

```sh
python3 tools/build_lab.py --idemu /path/to/IDEmu --qemu /path/to/qemu-11.1.2.tar.xz --board /path/to/matching/cic
docker image inspect chavder-cic-lab:1 --format '{{.Id}}'
```

On Windows use `py -3` in place of `python3`. Omit `--board` to use the stock `src/cic` from your IDEmu tree. To move this runtime between your own compatible machines, use `docker save -o cic-runtime.tar chavder-cic-lab:1` and verify the image ID after loading.

## Data flow and troubleshooting

The host checks the [update notice](UPDATES.md) before the guest starts. Set `CHAVDER_CIC_OFFLINE=1` to skip this check. The launcher never pulls a runtime. It verifies the image bytes and passes them down a pipe to a non-root, read-only container with temporary memory-backed storage, no host mounts and no network. The guest verifies the bytes again, then runs the board. It returns startup stages and 1280 × 480 RGB frames directly to the desktop. No frame server or browser is required.

- A missing runtime or wrong image ID calls for checking the selected local Docker context and board version.
- On a checksum error verify the source files against trusted records before changing the manifest.
- If the guest stops during boot, check the board and image pair. A machine can boot without every vehicle menu becoming available.
- Automated builds use synthetic data for the pipes and guest checks. They do not have access to your firmware.
