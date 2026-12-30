# Install Chavder CIC Desktop 0.3.2

Choose one download. The interactive demo runs without separate runtime packages, Homebrew, Python, Docker, firmware or a vehicle. No GitHub account is required.

## Download

| System | Download |
| --- | --- |
| [Windows 10 or 11 x64](#windows) | [Chavder-CIC-Setup.exe](https://github.com/chavder-1st/BMW-CIC-Emulator/releases/download/v0.3.2/Chavder-CIC-Setup.exe) |
| [macOS 15 or later on Apple silicon](#macos) | [Chavder-CIC-macOS-ARM64.dmg](https://github.com/chavder-1st/BMW-CIC-Emulator/releases/download/v0.3.2/Chavder-CIC-macOS-ARM64.dmg) |
| [Ubuntu 22.04 or 24.04 Desktop x64](#linux) | [Chavder-CIC-Linux-x86_64.AppImage](https://github.com/chavder-1st/BMW-CIC-Emulator/releases/download/v0.3.2/Chavder-CIC-Linux-x86_64.AppImage) |

The Windows installer is unsigned. The Mac app uses an ad hoc signature and has no Apple notarization. Your operating system may ask for confirmation or block the first launch. Keep security protections enabled. Only open a download you trust. See [Apple's app safety guidance](https://support.apple.com/en-us/102445).

## Windows

1. Double-click **Chavder-CIC-Setup.exe**. Choose English or German.
2. Follow the installer. Keep **Create a desktop shortcut** selected if you want a desktop icon.
3. Choose **Finish** to launch the app. Next time, open **Chavder CIC Desktop** from Start or the desktop.

Setup installs for your account and includes the required DLLs. To remove it, use **Settings → Apps → Installed apps**.

## macOS

1. Double-click **Chavder-CIC-macOS-ARM64.dmg** in Finder.
2. Drag **Chavder CIC Desktop** onto **Applications** in the window that opens.
3. Eject the disk image. Double-click **Chavder CIC Desktop** in Applications.

This release runs on Apple silicon Macs. To remove the app, move it from Applications to the Trash.

## Linux

1. Save **Chavder-CIC-Linux-x86_64.AppImage** in a folder where you can run programs.
2. Right-click it, open **Properties** and enable **Executable as Program**. Browsers usually clear this permission on download.
3. Double-click the AppImage. If your file manager offers a choice, select **Run**.

The AppImage can extract itself when FUSE is unavailable. Keep the file to run the app again. Delete it to remove the app.

## First launch

The **Demo** menu opens with synthetic data. Use the arrow keys to move, Enter to select and Esc to go back. Switch between German and English using the language button. See [all controls](DESKTOP.md#use-the-controls) and [startup notices](UPDATES.md).

The optional [portable lab](PORTABLE-LAB.md) is a separate workflow. It requires your own compatible system files, Python 3.9 or later and a local Docker engine running Linux containers. The downloads contain no BMW firmware and provide no Apple CarPlay or vehicle connection.

## Check the download

Compare the SHA-256 hash of your download with [SHA256SUMS](https://github.com/chavder-1st/BMW-CIC-Emulator/releases/download/v0.3.2/SHA256SUMS) from the [release page](https://github.com/chavder-1st/BMW-CIC-Emulator/releases/tag/v0.3.2). Run the matching command in your download folder. If the hashes differ, stop and download the file again.

| System | Command |
| --- | --- |
| Windows PowerShell | `(Get-FileHash .\Chavder-CIC-Setup.exe -Algorithm SHA256).Hash` |
| macOS Terminal | `shasum -a 256 Chavder-CIC-macOS-ARM64.dmg` |
| Linux Terminal | `sha256sum Chavder-CIC-Linux-x86_64.AppImage` |

## Portable archives

For the optional lab or a command-line installation, extract one of these archives into a new folder. Keep the launcher and its support files together.

- [Windows ZIP](https://github.com/chavder-1st/BMW-CIC-Emulator/releases/download/v0.3.2/Chavder-CIC-Windows-X64.zip) — open `chavder-cic.exe` next to the DLLs. The portable ZIP may need the [Visual C++ v14 x64 runtime](https://learn.microsoft.com/en-us/cpp/windows/latest-supported-vc-redist?view=msvc-170).
- [macOS tar.gz](https://github.com/chavder-1st/BMW-CIC-Emulator/releases/download/v0.3.2/Chavder-CIC-macOS-ARM64.tar.gz) — use Homebrew under `/opt/homebrew` to run `brew install sdl2-compat freetype json-c libpng`. Run `./chavder-cic` in the extracted folder.
- [Linux tar.gz](https://github.com/chavder-1st/BMW-CIC-Emulator/releases/download/v0.3.2/Chavder-CIC-Linux-X64.tar.gz) — on Ubuntu 24.04, run `sudo apt install libsdl2-2.0-0 libcurl4t64 libjson-c5 libfreetype6 libpng16-16t64 fonts-dejavu-core` and start `./chavder-cic` in the extracted folder.

This software is based in part on the work of the [FreeType Team](https://freetype.org/).
