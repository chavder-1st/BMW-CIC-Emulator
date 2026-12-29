# Install Chavder CIC Desktop 0.3.0

The demo runs on your computer without Python, Docker, BMW firmware or a car. Release downloads are public. You do not need a GitHub account.

## Download

Save the archive for your system in **Downloads**. Extract it once using the steps below. If you already have the extracted files, skip the download and extraction steps.

| Installation steps | Direct download |
| --- | --- |
| [Windows · Intel or AMD, 64-bit](#windows) | [Chavder-CIC-Windows-X64.zip](https://github.com/chavder-1st/BMW-CIC-Emulator/releases/download/v0.3.0/Chavder-CIC-Windows-X64.zip) |
| [Linux · Ubuntu 24.04, Intel or AMD, 64-bit](#linux) | [Chavder-CIC-Linux-X64.tar.gz](https://github.com/chavder-1st/BMW-CIC-Emulator/releases/download/v0.3.0/Chavder-CIC-Linux-X64.tar.gz) |
| [macOS 15 or later · Apple silicon](#macos) | [Chavder-CIC-macOS-ARM64.tar.gz](https://github.com/chavder-1st/BMW-CIC-Emulator/releases/download/v0.3.0/Chavder-CIC-macOS-ARM64.tar.gz) |

### Check the download

Open [SHA256SUMS](https://github.com/chavder-1st/BMW-CIC-Emulator/releases/download/v0.3.0/SHA256SUMS). In the download folder, run the command for your system on the original archive. Compare the full hash with the entry for that filename. Letter case does not matter. If the hashes differ, stop and download the archive again from the [release page](https://github.com/chavder-1st/BMW-CIC-Emulator/releases/tag/v0.3.0).

| System | Command |
| --- | --- |
| Windows PowerShell | `(Get-FileHash .\Chavder-CIC-Windows-X64.zip -Algorithm SHA256).Hash` |
| Linux Terminal | `sha256sum Chavder-CIC-Linux-X64.tar.gz` |
| macOS Terminal | `shasum -a 256 Chavder-CIC-macOS-ARM64.tar.gz` |

## Windows

1. In **Downloads**, right-click `Chavder-CIC-Windows-X64.zip` and choose **Extract All**.
2. Open the extracted folder and double-click **`chavder-cic.exe`**. Keep the DLL files and the `licenses` folder beside it.

If Windows reports a missing `MSVCP140.dll`, `VCRUNTIME140.dll` or `VCRUNTIME140_1.dll`, install the latest [Microsoft Visual C++ v14 Redistributable for x64](https://learn.microsoft.com/en-us/cpp/windows/latest-supported-vc-redist?view=msvc-170). Then reopen `chavder-cic.exe`.

## Linux

1. Open **Downloads** on Ubuntu 24.04. Right-click an empty area and choose **Open in Terminal**.
2. Install the required packages once.

   ```sh
   sudo apt update
   sudo apt install libsdl2-2.0-0 libcurl4t64 libjson-c5 libfreetype6 libpng16-16t64 fonts-dejavu-core
   ```

3. Extract the archive into a new folder and start the app.

   ```sh
   mkdir Chavder-CIC-0.3.0
   tar -xzf Chavder-CIC-Linux-X64.tar.gz -C Chavder-CIC-0.3.0
   cd Chavder-CIC-0.3.0
   ./chavder-cic
   ```

Next time, open a terminal in the folder containing `chavder-cic` and run `./chavder-cic`.

## macOS

1. In **Finder → Downloads**, double-click `Chavder-CIC-macOS-ARM64.tar.gz`.
2. Open **Terminal**. The app expects libraries in the default Apple silicon [Homebrew](https://brew.sh/) location, `/opt/homebrew`. Install Homebrew there if needed and follow its **Next steps**. Then run this command once.

   ```sh
   brew install sdl2-compat freetype json-c libpng
   ```

3. Type `cd` followed by a space. Drag the folder containing `chavder-cic` from Finder into Terminal and press **Return**.
4. Start the app.

   ```sh
   ./chavder-cic
   ```

Repeat steps 3 and 4 to start it again. The [older Mac preview](https://github.com/chavder-1st/BMW-CIC-Emulator/blob/main/docs/INSTALL-PREVIEW.md) has a separate DMG installer.

## First launch

The **Demo** menu opens. Press **↓** to move, **Enter** to select and **Esc** to go back. Use the language button to switch between English and German. See [all controls](DESKTOP.md#use-the-controls).

For the original CIC display, follow the [portable lab guide](PORTABLE-LAB.md). The lab launchers `Start-CIC.cmd` and `Start-CIC.sh` require Python 3.9 or later, a local Docker engine running Linux containers and your own prepared system files. The public download contains no BMW firmware.

## If you get stuck

- **Only source files?** **Code → Download ZIP** gives you the source code. Use [Desktop downloads](#download) for the app.
- **Other missing DLL or library?** On Windows, extract the full ZIP again and keep the files together. On Linux or macOS, repeat the package installation step.
- **App blocked?** These packages lack a verified publisher signature. Keep system protections enabled. You can [build locally](DESKTOP.md#build-from-source) instead.

This software is based in part on the work of the [FreeType Team](https://freetype.org/).
