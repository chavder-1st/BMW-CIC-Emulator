# Using Chavder CIC

The macOS app opens on the simulated CIC display. Press **Tab** to switch between that view and the developer panel. Press **H** for the controls. Click to dismiss help, then press **Tab** to return to the display.

The simulation runs locally. It cannot connect to a vehicle, run CIC firmware or project CarPlay or Android Auto. Calls, audio, pairing, navigation and parking are simulated. The optional GitHub importer accesses the network only when you ask it to fetch an extension.

## Explore the first launch

After the startup screen, **Navigation** is highlighted. The initial display language is German. To switch to English, press **Tab**, click **DE** in the toolbar and press **Tab** again.

The main menu has eight entries in order.

1. CD/Multimedia
2. Radio
3. Telephone
4. Navigation
5. Office
6. ConnectedDrive
7. Vehicle info
8. Settings

A clean installation contains **no extensions or example apps**. **Vehicle info** starts with **Vehicle status** and **On-board computer**. Developer tools and simulated sensor controls stay outside the main menu.

Try these paths after startup.

- Press **N**, then **Return** to open **Navigation → Version**. The version and map text, including `401211.2.14`, is a fixed display sample. The simulator does not detect firmware or load maps. **Options → Version** is also available from Navigation.
- Press **D**, then **Return** to open **CD/Multimedia → External devices**. The initial list shows three disconnected devices, **Front AUX** checked and **PlugIn**. Use **Options** to manage extensions.
- Open **ConnectedDrive → Roadside assistance**. On a fresh launch the phone is disconnected. Press **T** and choose **Pair phone** to try a simulated call. No telephone number is dialled.

## Controls

| Key or gesture | Action |
| --- | --- |
| **↑** / **↓**, scroll over the display or drag the outer ring | Turn the controller backward or forward. Selection wraps. In an extension this changes pages. |
| **→**, **Return**, controller centre or a menu row | Push to open the selection. In an extension this sends a press. |
| **←**, **Escape**, **Delete** or **BACK** | Dismiss one interruption, close an extension or return to the preceding menu and row. |
| **M** | Return to the main menu. |
| **O** or right-click | Open or close Options. |
| **N**, **T**, **R**, **D** | Open Navigation, Telephone, Radio or CD/Multimedia. |
| **P**, **+**, **−** | Toggle simulated playback or adjust the simulated volume. |
| **B**, **Space** | Toggle standby or pause the simulation, respectively. |
| **Tab** or **⌘1** | Switch between the display and developer panel. |
| **H** or **?** | Show help in the developer panel. |
| **L** or **⌘L** | Open Add extension. |
| **S** | Save the current window content as a PNG. |
| **Shift-S** or **⌘S** | Export only the display as a PNG at 1280 × 480 or 800 × 480. |
| **⌘R** | Restart the current scenario and return to the startup screen. |
| **Control-Command-F** | Toggle full screen. |

The **Simulation** menu in the macOS menu bar also provides shortcuts for changing views, opening Options, adding or removing extensions, exporting the display and restarting.

## Developer panel

The toolbar selector starts the chosen scenario at zero. Use the adjacent pause and restart buttons to compare runs. The toolbar shows elapsed simulation time. The display clock starts at 15:17. Click the resolution above the display to switch layouts. **Settings** also lets you change language, day or night appearance, resolution, profile and units.

- **Sensors** has two pages of [synthetic signals](VEHICLE_DATA.md). Drag a bar to set a manual value, click the eye to hide the signal or click the reset arrow to release the override. The controls remain editable while paused.
- **Apps** shows up to five entries. Use **Show all in menu** to see every installed extension. **Test fault** stops a running extension and returns to the main menu. You can reopen it from **Vehicle info**.
- **Log** keeps the most recent 120 events in memory. Scroll to inspect earlier events or choose **Save log**. CPU estimates process time relative to one core. RAM shows resident process memory. The initial CPU sample takes about one second.

The virtual steering wheel changes tracks, stations, playback and volume. The microphone button generates a simulated event. To try several interruptions, enable **Camera** and **PDC** in **Sensors**, then press **B** for standby. Press **Return** three times. The display moves through the camera, parking sensors and previous view. An open extension receives no controller events or ticks until all interruptions clear. Standby also stops the simulation clock.

## Add or remove an extension

Choose **Options → Add extension**. Select **File or folder …** for a local JSON file or a folder containing `chavder.app.json`. Alternatively, paste a public GitHub repository or JSON file link and choose **Fetch from GitHub**. A repository must provide `chavder.app.json` in its root. Only a compatible display manifest can be imported. See [extension formats and troubleshooting](PLUGINS.md) for examples and unsupported projects.

When no extension is running, the new entry is selected. Press **Return** to open it. Installed entries appear above the standard rows in **Vehicle info** and in **Options → Extensions**. Reusing an ID replaces its installed copy. Use **Options → Remove extension …** to select an ID and confirm removal.

The app keeps its state under `~/Library/Application Support/Chavder CIC/`. The `settings.json` file stores language, appearance, resolution, units, profile, scenario and volume. The `Extensions/` directory holds installed manifests. Manual sensor values, phone state, controller counters and the event log are session-only.

## Repeat from Terminal

From the repository root, build the app and start a local test. Quit any open instance first.

```sh
make app
"dist/Chavder CIC.app/Contents/MacOS/ChavderCIC" --scenario winter --app "$PWD/examples/probe.json"
```

Press **Return** to open the selected extension. The `--app` flag loads a local JSON file for this run only. The `--scenario` choice is saved as a preference. See [scenario keys](VEHICLE_DATA.md#scenarios) for all 15 options.

## Run the checks

Run these commands from the repository root on an Apple silicon Mac with the Swift toolchain.

```sh
make check
make review
```

`make check` runs the core tests in debug and optimized builds, assembles the app, checks its property list and checks the syntax of the build, installer and packaging scripts. The importer tests use simulated responses.

`make review` requires a graphical macOS session. It runs the native app with `--review`, bypasses saved settings and installed extensions, verifies an empty initial registry, then loads the two repository examples for interaction checks. Look in `build/review/` for PNGs of the menus, both display sizes, extensions and developer tools. Terminal reports timing percentiles and memory use for 300 native updates. These measurements describe the review run on that Mac. They cannot predict real CIC performance.
