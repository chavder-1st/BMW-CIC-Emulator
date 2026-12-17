import Foundation

struct Preferences: Codable, Equatable {
    var version = 1
    var german = true
    var night = false
    var compact = false
    var imperial = false
    var profile = "F30"
    var scenario: Scenario = .city
    var volume = 48

    static func read(_ url: URL) throws -> Self {
        guard let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size < 4096 else {
            throw CocoaError(.fileReadCorruptFile)
        }
        let data = try Data(contentsOf: url)
        let result = try JSONDecoder().decode(Self.self, from: data)
        guard result.version == 1, ["F30", "Basic"].contains(result.profile),
            (0...100).contains(result.volume)
        else { throw CocoaError(.fileReadCorruptFile) }
        return result
    }
}

enum Screen: String, CaseIterable {
    case home, media, radio, phone, navigation, office, connected, vehicle, settings
    case apps, external, version, signals, music, options
}

enum Command: String, CaseIterable {
    case left, right, east, west, press, back, menu, option, nav, tel, radio, media
    case play, previous, next, louder, quieter, voice
}

final class Studio {
    // Use English keys as the fallback. The standalone test runner reads the same catalog from source.
    static let translations: [String: String] = {
        let local = URL(fileURLWithPath: "assets/Localization/de.json")
        let source =
            Bundle.main.url(forResource: "de", withExtension: "json", subdirectory: "Localization")
            ?? local
        guard let data = try? Data(contentsOf: source) else { return [:] }
        return (try? JSONDecoder().decode([String: String].self, from: data)) ?? [:]
    }()
    let v = Vehicle()
    let plugins: Plugins
    let directory: URL?
    var preferences = Preferences() { didSet { if oldValue != preferences { save() } } }
    var de: Bool { preferences.german }
    var night: Bool { preferences.night }
    private(set) var screen = Screen.home
    private(set) var selection = 3
    private var parents: [(screen: Screen, index: Int)] = []
    private(set) var externalIndex = 3
    private(set) var mediaIndex = 2
    private(set) var connectedIndex = 0
    private var collection = 1
    private var call: String?
    var callActive: Bool { v.phone && call != nil }
    private var bass = false
    private(set) var log = [String]()
    private var suspended = false
    private(set) var playing = false
    private(set) var track = 0
    private(set) var station: Int?
    var guided = false
    private(set) var lastURL: URL?
    private var lastID: String?
    var panel = 0
    var notice = ""
    var noticeTime = 0
    let tracks = ["Midnight Circuit", "Polar Lights", "Southbound"]
    let stations = ["96.8   Studio FM", "101.2   Nord", "104.5   Metro"]
    var source: String {
        if let station { return stations[station] }
        return mediaIndex == 2 ? externalItems[externalIndex] : tracks[track]
    }
    var audioLabel: String {
        if station != nil { return "FM" }
        if mediaIndex == 2 { return "AUX" }
        return mediaIndex == 0 ? "CD" : t("Music")
    }
    var overlay: Bool { v.standby || v.reverse || v.pdc }
    var clock: String {
        let t = Int(v.elapsed)
        return String(format: "%02d:%02d", t / 60, t % 60)
    }

    init(directory: URL?, examples: URL? = nil) {
        self.directory = directory
        plugins = Plugins(directory: directory)
        plugins.log = { [weak self] in self?.record($0) }
        if let folder = directory {
            let url = folder.appendingPathComponent("settings.json")
            if FileManager.default.fileExists(atPath: url.path) {
                do { preferences = try Preferences.read(url) } catch {
                    record("Invalid settings. Using defaults.")
                }
            }
        }
        v.profile = preferences.profile
        v.phone = false
        v.start(preferences.scenario)
        plugins.restore()
        // The shipping app has no bundled extensions. Only tests pass a fixture directory.
        if let examples {
            for file in ["grid.json", "probe.json"] {
                do { try plugins.load(examples.appendingPathComponent(file)) } catch {
                    record("Example missing or invalid.")
                }
            }
        }
        record("Session started · " + v.scenario.rawValue)
    }

    func t(_ english: String) -> String { de ? (Self.translations[english] ?? english) : english }
    func record(_ line: String) {
        log.append("\(clock)   \(line)")
        if log.count > 120 { log.removeFirst() }
    }

    func save() {
        guard let directory else { return }
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try JSONEncoder().encode(preferences).write(
                to: directory.appendingPathComponent("settings.json"), options: .atomic)
        } catch { record("Settings write failed.") }
    }

    func announce(_ text: String) {
        notice = text
        noticeTime = 24
    }
    func start(_ scenario: Scenario) {
        noticeTime = 0
        v.start(scenario)
        preferences.scenario = scenario
        sync()
        record("Scenario · " + scenario.rawValue)
    }

    func sync() {
        if !v.phone { call = nil }
        if overlay != suspended {
            suspended = overlay
            plugins.send(suspended ? "suspend" : "resume")
            record(suspended ? "Overlay entered" : "Overlay cleared")
        }
    }

    func tick() {
        if noticeTime > 0 { noticeTime -= 1 }
        sync()
        guard !v.paused && !v.standby else { return }
        let old = v.connected
        v.tick(0.1)
        if old != v.connected { record("Data bus reconnected") }
        if !overlay { plugins.send("tick") }
    }

    func formatted(_ s: Sensor) -> String {
        guard var value = v.value(s) else { return "—" }
        var unit = s.unit
        if preferences.imperial {
            if s == .speed {
                value /= 1.609344
                unit = "mph"
            }
            if unit == "°C" {
                value = value * 1.8 + 32
                unit = "°F"
            }
        }
        let text = String(format: "%.*f", s.digits, value)
        return (de ? text.replacingOccurrences(of: ".", with: ",") : text) + " " + unit
    }

    var signals: [String: String] {
        var data = Dictionary(
            uniqueKeysWithValues: Sensor.allCases.map { ($0.rawValue, formatted($0)) })
        data["phone"] = v.phone ? t("Paired") : t("Offline")
        data["engine"] = v.engine ? t("On") : t("Off")
        data["time"] = clock
        data["scenario"] = v.scenario.name(de)
        return data
    }

    let pages: [Screen] = [
        .media, .radio, .phone, .navigation, .office, .connected, .vehicle, .settings,
    ]
    var mediaItems: [String] {
        ["CD/DVD", t("Music collection"), t("External devices"), t("Tone"), "Bluetooth (Audio)"]
    }
    var connectedItems: [String] {
        [
            t("Roadside assistance"), "BMW Online", "Internet", "Hotline", t("Your service partner"),
            t("Service status"),
        ]
    }
    var externalItems: [String] {
        Array(repeating: t("Not connected"), count: 3) + [t("Front AUX"), "PlugIn"]
    }
    // A display fixture only. No map data, firmware identification or vehicle lookup.
    let versionItems = [
        "ECE", "BMW Group", "401211.2.14", "Road Map Europe West PREMIUM (USB) 2022",
    ]

    func title(_ page: Screen) -> String {
        switch page {
        case .home: return t("Main menu")
        case .vehicle: return t("Vehicle info")
        case .media: return "CD/Multimedia"
        case .radio: return "Radio"
        case .phone: return t("Telephone")
        case .navigation: return "Navigation"
        case .office: return "Office"
        case .connected: return "ConnectedDrive"
        case .apps: return t("Extensions")
        case .options: return t("Options")
        case .settings: return t("Settings")
        case .external: return t("External devices")
        case .version: return "Version"
        case .signals: return t("Vehicle data")
        case .music: return mediaItems[collection]
        }
    }

    var items: [String] {
        switch screen {
        case .home: return pages.map(title)
        case .vehicle:
            return plugins.apps.map { $0.title(de: de) } + [t("Vehicle status"), t("On-board computer")]
        case .options:
            var commands = [t("Add extension"), title(.apps), t("Developer panel"), title(.settings)]
            if parents.last?.screen == .navigation { commands.append(title(.version)) }
            return commands + [t("Remove extension …")]
        case .signals: return Sensor.allCases.map { $0.name(de) }
        case .media: return mediaItems
        case .music: return tracks
        case .external: return externalItems
        case .radio: return stations
        case .phone:
            return [
                v.phone ? t("Disconnect phone") : t("Pair phone"),
                callActive ? t("End simulated call") : t("Simulate call"),
            ]
        case .navigation:
            return [title(.version), guided ? t("Stop guidance") : t("Start demo route")]
        case .version: return versionItems
        case .office: return [t("Contacts"), t("Messages"), t("Calendar")]
        case .connected: return connectedItems
        case .apps: return plugins.apps.map { $0.title(de: de) } + [t("Add extension")]
        case .settings:
            return [
                t("Language") + "   ·   " + (de ? "DE" : "EN"),
                night ? t("Night mode") : t("Day mode"),
                preferences.compact ? "800 × 480" : "1280 × 480",
                t("Profile") + "   ·   " + v.profile,
                preferences.imperial ? "mph  ·  °F" : "km/h  ·  °C",
                "Standby",
            ]
        }
    }

    // A shortcut starts a new path. A submenu keeps the exact row of its caller.
    func go(_ page: Screen) {
        plugins.close()
        if page == .home {
            selection = parents.first?.index ?? selection
            screen = .home
            parents.removeAll(keepingCapacity: true)
            return
        }
        if page == .options || page == .apps {
            if screen != .options {
                if parents.last?.screen == .options { back() } else { enter(.options) }
            }
            if page == .apps {
                selection = 1
                enter(.apps)
            }
            return
        }
        let parent: (Screen, Int)?
        switch page {
        case .external: parent = (.media, 2)
        case .music: parent = (.media, collection)
        case .version: parent = (.navigation, 0)
        case .signals: parent = (.vehicle, 1)
        default: parent = nil
        }
        parents = [(.home, pages.firstIndex(of: parent?.0 ?? page) ?? 3)]
        if let parent { parents.append(parent) }
        screen = page
        selection = page == .media ? 2 : 0
    }

    private func enter(_ page: Screen) {
        plugins.close()
        parents.append((screen, selection))
        screen = page
        selection = page == .media ? 2 : 0
    }

    private func back() {
        if plugins.active != nil {
            plugins.close()
        } else if let last = parents.popLast() {
            screen = last.screen
            selection = last.index
            clampSelection()
        }
    }

    func clampSelection() {
        selection = min(selection, max(0, items.count - 1))
    }

    private func simulatedCall(_ label: String) {
        guard v.phone else {
            announce(t("No phone connected"))
            return
        }
        // Calls are state changes only. No dialer, telephone numbers or network requests.
        call = call == nil ? label : nil
        announce(call == nil ? t("Simulated call ended") : t("Simulated call") + " · " + label)
    }

    func openApp(_ id: String) {
        guard !overlay, let pos = plugins.apps.firstIndex(where: { $0.id == id }) else { return }
        if screen != .apps && screen != .vehicle { go(.vehicle) }
        selection = pos
        plugins.open(id)
    }

    func load(_ url: URL) throws {
        focus(try plugins.load(url), from: url)
    }

    func installLocal(_ url: URL) throws {
        focus(try plugins.installLocal(url), from: url)
    }

    func install(_ data: Data, from source: URL? = nil) throws {
        focus(try plugins.install(data), from: source?.isFileURL == true ? source : nil)
    }

    func uninstall(_ id: String) throws {
        try plugins.uninstall(id)
        if lastID == id {
            lastID = nil
            lastURL = nil
        }
        if let app = plugins.active, let index = plugins.apps.firstIndex(where: { $0.id == app.id }) {
            selection = index
        } else {
            clampSelection()
        }
    }

    private func focus(_ id: String, from source: URL?) {
        lastID = id
        lastURL = source
        if plugins.active == nil {
            if screen != .apps && screen != .vehicle { go(.vehicle) }
            selection = plugins.apps.firstIndex { $0.id == id } ?? 0
        }
    }

    var requestLoad: (() -> Void)?
    var requestTools: (() -> Void)?
    var requestRemove: (() -> Void)?
    func changeProfile() {
        v.profile = v.profile == "F30" ? "Basic" : "F30"
        preferences.profile = v.profile
        record("Profile · " + v.profile)
    }

    func choose(_ index: Int) {
        guard items.indices.contains(index), !overlay, plugins.active == nil else { return }
        selection = index
        switch screen {
        case .home: enter(pages[index])
        case .apps:
            if index == plugins.apps.count { requestLoad?() } else { openApp(plugins.apps[index].id) }
        case .settings:
            switch index {
            case 0: preferences.german.toggle()
            case 1: preferences.night.toggle()
            case 2: preferences.compact.toggle()
            case 3: changeProfile()
            case 4: preferences.imperial.toggle()
            default:
                v.standby = true
                sync()
            }
        case .options:
            switch index {
            case 0: requestLoad?()
            case 1: enter(.apps)
            case 2: requestTools?()
            case 3: enter(.settings)
            case 4 where parents.last?.screen == .navigation: enter(.version)
            default:
                requestRemove?()
                clampSelection()
            }
        case .vehicle:
            if index < plugins.apps.count {
                openApp(plugins.apps[index].id)
            } else if index == plugins.apps.count {
                announce(t("No active warnings in simulation"))
            } else {
                announce(t("Simulation time") + " · " + clock)
            }
        case .signals: panel = 0
        case .phone:
            if index == 0 {
                v.phone.toggle()
                sync()
            } else {
                simulatedCall(t("Demo contact"))
            }
        case .office:
            if index == 0 {
                enter(.phone)
            } else {
                announce(index == 1 ? t("No messages") : t("No appointments"))
            }
        case .connected:
            connectedIndex = index
            switch index {
            case 0, 3, 4: simulatedCall(connectedItems[index])
            case 5: announce(t("Service status") + " · " + t("Offline"))
            default: announce(t("Online services unavailable in simulation"))
            }
        case .navigation:
            if index == 0 { enter(.version) } else { guided.toggle() }
        case .version: back()
        case .media:
            switch index {
            case 0, 1:
                collection = index
                enter(.music)
            case 2: enter(.external)
            case 3:
                bass.toggle()
                announce(t("Bass boost") + " · " + (bass ? t("On") : t("Off")))
            default: enter(.phone)
            }
        case .external:
            switch index {
            case 2: enter(.phone)
            case 3:
                mediaIndex = 2
                externalIndex = index
                station = nil
                playing = true
                announce(t("Front AUX"))
            default: announce(t("No device connected"))
            }
        case .music:
            playing = (station != nil || mediaIndex != collection || track != index) ? true : !playing
            track = index
            mediaIndex = collection
            station = nil
        case .radio:
            playing = station == index ? !playing : true
            station = index
        }
    }

    func command(_ input: Command) {
        record("Input · " + input.rawValue)
        let c: Command = input == .east ? .press : input == .west ? .back : input
        if overlay {
            if [.back, .menu, .press].contains(c) {
                if v.standby {
                    v.standby = false
                } else if v.reverse {
                    v.reverse = false
                } else {
                    v.pdc = false
                }
                sync()
            }
            return
        }
        if plugins.active != nil && [.left, .right, .press].contains(c) {
            plugins.send(c.rawValue)
            return
        }
        switch c {
        case .left, .right:
            guard screen != .version else { return }
            let count = items.count
            selection = (selection + (c == .left ? count - 1 : 1)) % count
        case .press, .east: choose(selection)
        case .menu: go(.home)
        case .back, .west: back()
        case .option:
            if screen == .options { back() } else { go(.options) }
        case .nav: go(.navigation)
        case .tel: go(.phone)
        case .radio: go(.radio)
        case .media: go(.media)
        case .play: playing.toggle()
        case .next, .previous:
            let step = c == .next ? 1 : -1
            if let current = station {
                station = (current + step + stations.count) % stations.count
            } else {
                if mediaIndex == 2 { mediaIndex = 1 }
                track = (track + step + tracks.count) % tracks.count
            }
        case .louder, .quieter:
            preferences.volume = min(100, max(0, preferences.volume + (c == .louder ? 4 : -4)))
        case .voice: announce(t("Voice button · simulation"))
        }
    }
}
