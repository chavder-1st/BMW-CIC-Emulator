# Install Chavder CIC Desktop

The demo runs on your computer without Docker, BMW firmware or a car.

## Download

1. Sign in to GitHub and open **[Desktop downloads](https://github.com/chavder-1st/BMW-CIC-Emulator/actions/workflows/desktop.yml?query=branch%3Amain+is%3Asuccess)**.
2. Click the **title** of the newest successful run on `main`. Scroll down to **Artifacts**.
3. Click the file name for your system in **Artifacts**. Save the ZIP to **Downloads**.
4. Choose your system below for the next steps.

| Installation steps | File to click under Artifacts |
| --- | --- |
| [Windows · Intel or AMD, 64-bit](#windows) | `Chavder-CIC-Windows-X64` |
| [Linux · Ubuntu 24.04, Intel or AMD, 64-bit](#linux) | `Chavder-CIC-Linux-X64` |
| [macOS 15 or later · Apple silicon](#macos) | `Chavder-CIC-macOS-ARM64` |

GitHub wraps each package in a ZIP. **Extract both layers.** Skip any extraction step your browser already completed.

## Windows

1. In **Downloads**, right-click `Chavder-CIC-Windows-X64.zip` and choose **Extract All**.
2. Open the extracted folder. The ZIP inside has the same name. Choose **Extract All** again.
3. Open the new folder and double-click **`chavder-cic.exe`**. Keep the DLL files and the `licenses` folder beside it.

## Linux

1. On Ubuntu 24.04, open **Downloads**. Right-click `Chavder-CIC-Linux-X64.zip` and extract it.
2. Open the folder containing `Chavder-CIC-Linux-X64.tar.gz`. Right-click an empty area and choose **Open in Terminal**.
3. Install the required packages once. Enter your Ubuntu password when prompted.

   ```sh
   sudo apt update
   sudo apt install libsdl2-2.0-0 libcurl4t64 libjson-c5 libfreetype6 libpng16-16t64 fonts-dejavu-core
   ```

4. In the same terminal, unpack the app and start it.

   ```sh
   tar -xzf Chavder-CIC-Linux-X64.tar.gz
   ./chavder-cic
   ```

Next time, open a terminal in the folder containing `chavder-cic` and run `./chavder-cic`.

## macOS

1. In **Finder → Downloads**, double-click `Chavder-CIC-macOS-ARM64.zip`. Then double-click `Chavder-CIC-macOS-ARM64.tar.gz`.
2. Open **Terminal**. If you need [Homebrew](https://brew.sh/), install it first and follow its **Next steps**. Then run this command once.

   ```sh
   brew install sdl2 freetype json-c libpng
   ```

3. Type `cd` followed by a space. Drag the folder containing `chavder-cic` from Finder into Terminal and press **Return**.
4. Start the app.

   ```sh
   ./chavder-cic
   ```

Repeat steps 3 and 4 to start it again. The [older Mac preview](https://github.com/chavder-1st/BMW-CIC-Emulator/blob/main/docs/INSTALL-PREVIEW.md) has a separate DMG installer.

## First launch

The **Demo** menu opens. Press **↓** to move, **Enter** to select and **Esc** to go back. Use the language button to switch between English and German. See [all controls](DESKTOP.md#use-the-controls).

For the original CIC display, follow the [portable lab guide](PORTABLE-LAB.md). It requires your own prepared system files and a compatible runtime. The public download contains no BMW firmware.

## If you get stuck

- **Only source files?** **Code → Download ZIP** gives you the source code. Use [Desktop downloads](#download) for the app.
- **Missing download?** Check that you are signed in. GitHub keeps these builds for 14 days. If all have expired, [build from source](DESKTOP.md#build-from-source).
- **Missing DLL or library?** On Windows, extract both ZIPs again and keep the files together. On Linux or macOS, repeat the package installation step.
- **App blocked?** These development builds are unsigned. Keep system protections enabled. You can [build locally](DESKTOP.md#build-from-source) instead.
