# Chavder CIC Desktop

The same C++17 window runs on Linux, Windows and macOS. It starts with a self-contained, interactive **Demo**. For the original CIC display, [start the portable lab](PORTABLE-LAB.md) with your own prepared images or connect to a local IDEmu service. This app is a desktop host. It cannot run a raw USB backup or connect to a car.

The host checks for [manually announced updates](UPDATES.md) on GitHub at startup. Set `CHAVDER_CIC_OFFLINE=1` for fully offline use.

## Run a tested build

Open [Desktop workflow runs](https://github.com/chavder-1st/BMW-CIC-Emulator/actions/workflows/desktop.yml). Choose a successful run for the branch and download the artifact for your operating system and CPU. Sign in to GitHub for artifact downloads. Extract the outer ZIP and the archive inside it. Builds are unsigned development snapshots. They expire after 14 days.

- **Windows x64** · Extract the entire folder and keep the DLLs and licenses beside `chavder-cic.exe`. Double-click the executable or start it from PowerShell in that folder.
- **Ubuntu 24.04 x64** · Install `libsdl2-2.0-0 libcurl4t64 libjson-c5 libfreetype6 libpng16-16t64 fonts-dejavu-core` with apt. In the extracted directory, run `./chavder-cic`. Other Linux distributions may need a source build.
- **macOS on Apple silicon** · Install the Homebrew runtime packages with `brew install sdl2 freetype json-c libpng`. Run `./chavder-cic` from the extracted directory. If your local runtime differs from the runner, build locally. For the existing AppKit apps and isolated lab, see the [Mac guide](../README.md).

## Use the controls

The language button changes the desktop and demo between English and German. Pass `--de` or `--en` for an explicit startup language. In the demo you can click rows directly. The round trip, radio, media controls, phone and trip computer all use synthetic data. There is no map service, telephone connection or sound.

| Action | Keyboard or mouse |
| --- | --- |
| Rotate and select | Scroll or Up/Down, then Enter |
| Tilt | Left/Right or Shift + Up/Down |
| Menu, Back, Option | M, Esc, O |
| Multimedia, Radio, Telephone, Navigation | D, R, T, N |
| Display only | F11, then Esc or F11 to exit |
| Export the current 1280 × 480 display | Ctrl+S or Command+S, or **Save PNG**. Use a writable working directory. Keep guest captures private. |

Select **Connect IDEmu** only after starting IDEmu locally on port 8765. The host can attach to an existing CIC or list prepared CIC environments. Select one with the arrows and choose **Start CIC**. When the live display is ready, use the iDrive controls. **Disconnect** returns to the demo and leaves the guest running. The host does not stop or replace a running guest.

The external backend is responsible for firmware, emulated hardware and guest compatibility. In the direct portable lab, **I** requests ignition and **P** toggles the traffic programme request. The additional instrument panel and guest language controls belong to the native Mac lab. It does not provide CarPlay.

## Build from source

Use CMake 3.20+, a C++17 compiler and Python 3 for the test fixtures. Install SDL2 2.0.14 or newer, libcurl, json-c 0.14 or newer, FreeType and libpng. The renderer uses Segoe UI, Arial or DejaVu Sans from the operating system.

### Linux and macOS

On Ubuntu run `sudo apt install build-essential cmake python3 libsdl2-dev libcurl4-openssl-dev libjson-c-dev libfreetype-dev libpng-dev fonts-dejavu-core`. On macOS use the Apple command line tools and `brew install cmake sdl2 freetype json-c libpng`.

```sh
cmake -S . -B build/desktop -DCMAKE_BUILD_TYPE=Release
cmake --build build/desktop --parallel
ctest --test-dir build/desktop --output-on-failure
./build/desktop/chavder-cic
```

### Windows

Use Visual Studio with Desktop development with C++, CMake, Python 3, and [vcpkg](https://github.com/microsoft/vcpkg). Set VCPKG_ROOT to the vcpkg installation directory. Run in PowerShell from the project root.

```powershell
& "$env:VCPKG_ROOT/vcpkg.exe" install sdl2:x64-windows freetype:x64-windows json-c:x64-windows curl:x64-windows libpng:x64-windows
cmake -S . -B build/desktop -A x64 "-DCMAKE_TOOLCHAIN_FILE=$env:VCPKG_ROOT/scripts/buildsystems/vcpkg.cmake"
cmake --build build/desktop --config Release --parallel
ctest --test-dir build/desktop -C Release --output-on-failure
.\build\desktop\Release\chavder-cic.exe
```

Tests use a temporary loopback peer and the SDL dummy display. They exercise RGB transfer, validation, connection states, input ordering, a busy guest, disconnect, demo menus, pointer scaling, mixed keyboard and mouse input, and PNG export. They do not boot BMW software. Test screenshots live in the build tree. No guest files are required or distributed.
