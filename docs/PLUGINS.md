# Extensions for Chavder CIC

An extension is a UTF-8 JSON file called a *manifest*. It describes labelled cells for simulated readings and controller events. Chavder CIC draws every page. An extension cannot execute code, open files, make network requests or access a car. The host cannot run firmware, native CIC programs, CarPlay or Android Auto.

The macOS download contains **no example extensions**. A new installation starts with the standard menu. Once installed, extensions appear by name at the top of **Vehicle info**, above **Vehicle status** and **On-board computer**. The **PlugIn** row in **External devices** belongs to the simulated media menu.

## Install an extension

Press **O** or right-click the display and choose **Options → Add extension**. **L** opens the same dialog directly. Choose one of these sources.

| Source | Action |
| --- | --- |
| Local file | Choose **File or folder …** and select a regular `.json` file. |
| Local project | Choose a folder that contains `chavder.app.json` at its top level. |
| Public GitHub repository | Paste `https://github.com/OWNER/REPOSITORY` and click **Fetch from GitHub**. The importer looks for `chavder.app.json` on the default branch. |
| Specific GitHub file | Paste the GitHub file link, such as `https://github.com/OWNER/REPOSITORY/blob/main/examples/grid.json`. A direct `https://raw.githubusercontent.com/OWNER/REPOSITORY/main/examples/grid.json` link also works. |

You can also drop a file or project folder on the window. With no extension running, a successful import highlights the new row. Press **Return** to open it. To find it later, use **Vehicle info** or **Options → Extensions**.

Local installation and playback work offline. **Fetch from GitHub** makes an explicit HTTPS request to `raw.githubusercontent.com` for one manifest. It uses a temporary session without stored credentials, cookies or a local response cache. Redirects are blocked. The request has a 15-second timeout. There is no repository clone, build step or automatic update.

## Update or remove

- The desktop app validates the manifest and atomically saves a copy at `~/Library/Application Support/Chavder CIC/Extensions/<id>.json`. On startup it checks saved files in filename order. It skips invalid files and files whose names disagree with their IDs.
- **A matching ID replaces the previous version**, even if the filename or repository changed. Import a different ID to keep both. The registry holds 16 IDs. An update to the running extension resets its page and counters. Invalid candidates leave the existing copy intact.
- Press **Tab** and open **Apps → Reload last file** to reinstall the most recent local file. The source path lasts for the current session only. After a GitHub import or restart, this button opens the import dialog. Fetch again to update a remote extension.
- **Back** closes the current extension. **Options → Remove extension …** lets you select a title and ID, then confirm **Remove**. This removes the installed copy from the simulator. Your original project stays in place.

## Troubleshoot an import

Read the alert or press **Tab** and select **Log** for the failure reason.

| Symptom | What to check |
| --- | --- |
| Missing manifest, HTTP 404 or unreadable folder | Check that the selected folder or public default branch contains `chavder.app.json`. For a nested file, use its direct link or select the file itself. |
| Address rejected or redirect blocked | Use the full HTTPS GitHub repository or JSON file URL. Omit credentials, query strings, fragments and URL escapes. Use ASCII letters, digits, dots, underscores or hyphens in file paths. |
| Timeout or GitHub unavailable | Retry later or import a local copy. Private repositories require a local file. |
| Invalid structure or unsupported project | Check the schema below. A source tree, ZIP, disk image, executable or arbitrary JSON configuration cannot be installed. To preview a project's data layout, create a compatible manifest with supported sources. |
| Unknown signal or invalid text | Check case-sensitive source keys, caption length and whitespace. The whole file must pass validation. |
| File size or read error | Choose a readable, regular file of 1 byte to 32 KiB. Symbolic links as input files are rejected. |
| All slots in use or local storage unavailable | Remove an unused extension before adding a new ID. For a storage error, check write access to the application support directory and available disk space. |

## Build a two-page test

Save this example as `bench.json` and import it as a file. For a project folder or repository root, name it `chavder.app.json`.

```json
{
  "schema": "chavder.app/1",
  "id": "local.bench",
  "title": "Bench",
  "titleDE": "Prüfstand",
  "pages": [
    [
      { "source": "speed", "label": "Speed", "labelDE": "Tempo" },
      { "source": "rpm", "label": "Engine speed", "labelDE": "Drehzahl" },
      { "source": "battery", "label": "Voltage", "labelDE": "Spannung" }
    ],
    [
      { "source": "@page", "label": "Page", "labelDE": "Seite" },
      { "source": "@last", "label": "Last event", "labelDE": "Ereignis" },
      { "source": "@presses", "label": "Presses", "labelDE": "Tastendrücke" }
    ]
  ]
}
```

Open **Bench**. Press **Tab**, select **Sensors** and drag the speed bar. The first cell should track your change. Press **↓** to move to the second page and **Return** twice. The counter should read 2.

The source repository also includes two optional files. Import [Signal Grid](../examples/grid.json) to test nine readings and missing values. Use [Event Probe](../examples/probe.json) to test three pages of controller state, temperatures and connectivity. Press **↑** on its first page to wrap to the last page.

## Manifest rules

The same rules apply to local and downloaded files. Use unique object keys and only the fields listed below. Structural errors, unknown fields, unsupported versions and unknown sources reject the complete candidate. The parser uses Foundation's JSON decoding rules.

| Field | Type and limits |
| --- | --- |
| `schema` | Required string, exactly `chavder.app/1` |
| `id` | Required stable ID. Up to 48 ASCII bytes. Start with a lowercase letter. Continue with lowercase letters or digits. Single dots, underscores or hyphens may separate groups. |
| `title`, `titleDE` | English title and optional German title. Up to 24 characters each. |
| `pages` | Array of 1–8 pages. Each page contains 1–9 cell objects in display order. |
| Cell `source` | One of the case-sensitive keys below |
| Cell `label`, `labelDE` | English caption and optional German caption. Up to 16 characters each. |

Titles and labels must be nonempty. The UTF-8 limits are 96 bytes per title and 64 bytes per label. No leading or trailing whitespace, line breaks or control characters. Keep labels short enough for the target display. Omit a German field to fall back to English.

### Sources

| Key | Display value |
| --- | --- |
| `speed`, `rpm`, `boost`, `rail`, `torque` | Simulated road speed, engine speed, gauge boost pressure, fuel rail pressure and torque |
| `oil`, `coolant`, `transmission`, `intake` | Simulated temperatures |
| `ambient` | Simulated atmospheric pressure |
| `battery` | Simulated system voltage |
| `phone`, `engine`, `time`, `scenario` | Phone state, engine state, simulation time and selected scenario |
| `@page` | Current page and total pages, starting at 1 |
| `@last` | Most recent lifecycle transition or controller action, except ticks |
| `@presses`, `@ticks` | Accepted presses and host ticks since open or reload. Each stops at 999,999. A tick counts an event, independent of elapsed seconds. |

The host supplies [simulated signals](VEHICLE_DATA.md) as formatted values, including units where appropriate. It must handle sensor age and validity before calling the renderer. Missing or blank values display an em dash. A real formatted zero remains visible. The test app never interpolates readings.

## Swift host contract

Call [`Plugins`](../src/Applications/Plugins.swift) on the UI thread. `Plugins()` creates an in-memory registry. With `Plugins(directory:)`, call `restore()` at startup. Use `installLocal(_:)` for a file, `install(_:)` for downloaded bytes and `uninstall(_:)` for an ID. The desktop [session](../src/Session/Studio.swift) also tracks menu focus and the last local source.

```swift
let registry = Plugins()
registry.log = { message in print(message) }
try registry.load(URL(fileURLWithPath: "examples/probe.json"))
registry.open("chavder.probe")
registry.send("press")
let cells = registry.rows(["speed": "0 km/h"], de: false)
precondition(cells.last?.1 == "1")
registry.close()
```

- `apps` exposes the validated list. Each `TestApp` supplies `id`, `title` and `title(de:)`. Read `active` for the current app. With no active app, `rows(_:de:)` returns an empty list.
- `load(_:)` registers a file for the current run only. It throws a sanitized error on rejection and keeps the previous registry and running session. An active replacement preserves suspension. Reloading another app leaves the current session alone.
- `open(_:)` starts a session by ID. Selecting another app discards the old session. Opening the same ID preserves state. An unknown ID leaves the current session unchanged.
- `send(_:)` accepts the events below. Events outside this list or sent without a session have no effect.
- `close()` ends the current session. Closing twice is safe. `log` emits short English diagnostics without paths, file contents or tick messages.

| Event | Effect |
| --- | --- |
| `left`, `right` | Move one page with wraparound |
| `press` | Increment the press count |
| `tick` | Increment the tick count |
| `suspend`, `resume` | Suspend input and ticks or restore them. The host controls whether to draw live data while suspended. |
| `fault` | Simulate failure by ending the session, even while suspended. The validated app remains available for manual reopening. |

In the developer panel, **Apps → Test fault** stops the current session and returns to the main menu. Reopen the extension to start with fresh counters.

[Plugin tests](../tests/PluginTests.swift) cover both examples, replacement, malformed input, size limits, switching, suspension, recovery, log hygiene, capacity and a 10,000-tick run. [Session tests](../tests/SessionTests.swift) exercise local persistence and removal. [Importer tests](../tests/RepositoryTests.swift) check URL parsing, response status and payload limits offline.
