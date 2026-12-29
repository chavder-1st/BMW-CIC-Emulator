# Chavder CIC Desktop

The same C++17 window runs on Linux, Windows and macOS. It starts with a self-contained, interactive **Demo**. For the original CIC display, [start the portable lab](PORTABLE-LAB.md) with your own prepared images or connect to a local IDEmu service. This app is a desktop host. It cannot run a raw USB backup or connect to a car.

The host checks for [manually announced updates](UPDATES.md) on GitHub at startup. Set `CHAVDER_CIC_OFFLINE=1` for fully offline use.

## Run a tested build

Follow the [step-by-step download and installation guide](INSTALL.md) for Windows, Linux or macOS. For the native Mac apps and isolated lab, see the [Mac guide](https://github.com/chavder-1st/BMW-CIC-Emulator#native-macos-host).

## Use the controls

The language button changes the desktop and demo between English and German. Pass `--de` or `--en` for an explicit startup language. In the demo you can click rows directly. The round trip, radio, media controls, phone and trip computer all use synthetic data. There is no map service, telephone connection or sound.

| Action | Keyboard or mouse |
| --- | --- |
| Rotate and select | Scroll or Up/Down, then Enter |
| Tilt | Left/Right or Shift + Up/Down |
| Menu, Back, Option | M, Esc, O |
| Multimedia, Radio, Telephone, Navigation | D, R, T, N |
| Display only | F11, then Esc or F11 to exit |
| Export the current 1280 × 480 display | Ctrl+S or Command+S, or **Save PNG**. Use a writable working directory. When Finder starts the app in the system root, captures go to `~/Pictures/Chavder CIC/`. Keep guest captures private. |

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
