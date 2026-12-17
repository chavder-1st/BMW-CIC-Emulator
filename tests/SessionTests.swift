import Foundation

private let bundledExamples = URL(fileURLWithPath: "examples", isDirectory: true)

private func testNavigation() {
    let host = Studio(directory: nil)
    precondition(host.screen == .home && host.selection == 3 && !host.v.phone)
    precondition(
        host.pages == [.media, .radio, .phone, .navigation, .office, .connected, .vehicle, .settings])
    precondition(
        host.items == [
            "CD/Multimedia", "Radio", "Telefon", "Navigation", "Office",
            "ConnectedDrive", "Fahrzeuginfo", "Einstellungen",
        ])
    precondition(host.items == host.pages.map(host.title))

    // Every primary page is reachable with the dial, including the two ends of the list.
    for _ in 0..<3 { host.command(.left) }
    for (index, screen) in host.pages.enumerated() {
        precondition(host.selection == index)
        host.command(.press)
        let initial = screen == .media ? 2 : 0
        precondition(host.screen == screen && host.selection == initial && !host.items.isEmpty)
        host.command(.left)
        precondition(host.selection == (initial + host.items.count - 1) % host.items.count)
        host.command(.right)
        host.choose(-1)
        host.choose(host.items.count)
        precondition(host.selection == initial && host.screen == screen)
        host.command(.back)
        precondition(host.screen == .home && host.selection == index)
        host.command(.right)
    }
    precondition(host.selection == 0)
    host.command(.east)
    precondition(
        host.items == ["CD/DVD", "Musiksammlung", "Externe Geräte", "Klang", "Bluetooth (Audio)"])
    precondition(host.mediaIndex == 2 && host.selection == 2)
    host.command(.east)
    precondition(host.screen == .external && host.selection == 0 && host.externalIndex == 3)
    precondition(
        host.items == ["Nicht verbunden", "Nicht verbunden", "Nicht verbunden", "AUX vorn", "PlugIn"])
    host.choose(2)
    precondition(host.screen == .phone)
    host.command(.west)
    precondition(host.screen == .external && host.selection == 2)
    host.command(.west)
    precondition(host.screen == .media && host.selection == 2)
    host.command(.west)
    precondition(host.screen == .home && host.selection == 0)
    host.command(.nav)
    host.command(.east)
    precondition(host.screen == .version)
    precondition(
        host.items == ["ECE", "BMW Group", "401211.2.14", "Road Map Europe West PREMIUM (USB) 2022"])
    host.command(.right)
    precondition(host.selection == 0)
    host.command(.back)
    precondition(host.screen == .navigation && host.selection == 0)
    host.choose(1)
    precondition(host.guided)
    host.command(.option)
    precondition(host.screen == .options && host.items[4] == "Version")
    host.choose(4)
    precondition(host.screen == .version)
    host.command(.west)
    precondition(host.screen == .options && host.selection == 4)
    host.command(.option)
    precondition(host.screen == .navigation && host.selection == 1)
    host.command(.press)
    precondition(!host.guided)
    host.command(.option)
    host.choose(3)
    precondition(host.screen == .settings)
    host.choose(5)
    precondition(host.overlay && host.v.standby)
    host.command(.east)
    host.command(.back)
    precondition(!host.overlay && host.screen == .options && host.selection == 3)
    host.command(.back)
    precondition(host.screen == .navigation && host.selection == 1)
    host.command(.menu)
    precondition(host.screen == .home && host.selection == 3)
    host.choose(4)
    host.choose(0)
    precondition(host.screen == .phone)
    host.command(.back)
    precondition(host.screen == .office && host.selection == 0)
    host.command(.radio)
    host.command(.back)
    precondition(host.screen == .home && host.selection == 1)
}

private func testExtensionFlow() throws {
    let host = Studio(directory: nil)
    precondition(host.plugins.apps.isEmpty && host.plugins.active == nil)
    host.choose(6)
    precondition(host.screen == .vehicle && host.items == ["Fahrzeugstatus", "Bordcomputer"])
    var requests: [String] = []
    host.requestLoad = { requests.append("add") }
    host.requestTools = { requests.append("tools") }
    host.requestRemove = { requests.append("remove") }
    host.command(.option)
    precondition(
        host.items == [
            "Erweiterung hinzufügen", "Erweiterungen", "Entwicklerpanel",
            "Einstellungen", "Erweiterung entfernen …",
        ])
    host.command(.press)
    host.choose(2)
    host.choose(4)
    precondition(requests == ["add", "tools", "remove"])
    host.choose(1)
    precondition(host.screen == .apps && host.items == ["Erweiterung hinzufügen"])
    host.command(.back)
    precondition(host.screen == .options && host.selection == 1)
    try host.load(bundledExamples.appendingPathComponent("probe.json"))
    precondition(
        host.screen == .vehicle && host.items == ["Ereignistest", "Fahrzeugstatus", "Bordcomputer"])
    try host.load(bundledExamples.appendingPathComponent("grid.json"))
    precondition(host.selection == 1 && host.items[1] == "Signalraster")
    host.command(.east)
    precondition(host.plugins.active?.id == "chavder.grid")
    host.command(.west)
    precondition(host.plugins.active == nil && host.screen == .vehicle && host.selection == 1)
    host.command(.back)
    precondition(host.screen == .home && host.selection == 6)
    host.command(.option)
    host.choose(1)
    precondition(host.screen == .apps && host.items.count == 3)
    host.command(.press)
    precondition(host.plugins.active?.id == "chavder.probe")
    host.command(.menu)
    precondition(host.plugins.active == nil && host.screen == .home && host.selection == 6)
}

private func testAudioAndPhone() {
    let host = Studio(directory: nil, examples: bundledExamples)
    precondition(host.audioLabel == "AUX")
    host.command(.media)
    host.choose(1)
    host.command(.press)
    precondition(host.screen == .music && host.playing && host.source == host.tracks[0])
    host.command(.previous)
    precondition(host.track == host.tracks.count - 1)
    host.command(.next)
    precondition(host.track == 0)
    host.command(.tel)
    precondition(host.screen == .phone && !host.v.phone && host.playing)
    host.start(.dropout)
    host.command(.press)
    precondition(host.v.phone && !host.v.connected)
    host.choose(1)
    precondition(host.callActive)
    host.choose(0)
    precondition(!host.callActive && !host.v.phone)
    host.go(.connected)
    precondition(
        host.items == [
            "Pannenhilfe", "BMW Online", "Internet", "Hotline", "Ihr Servicepartner", "Dienstestatus",
        ])
    precondition(host.connectedIndex == 0 && host.selection == 0)
    host.command(.press)
    precondition(!host.callActive && host.notice == "Kein Telefon vorhanden.")
    host.v.phone = true
    host.choose(3)
    precondition(host.callActive && host.connectedIndex == 3)
    host.command(.press)
    precondition(!host.callActive)
    host.openApp("chavder.grid")
    precondition(host.v.phone && host.playing && host.source == host.tracks[0])
    host.command(.radio)
    host.command(.press)
    precondition(host.screen == .radio && host.plugins.active == nil)
    precondition(host.playing && host.station == 0 && host.audioLabel == "FM")
    host.command(.previous)
    precondition(host.source == host.stations.last)
    host.command(.next)
    host.command(.press)
    precondition(!host.playing && host.station == 0)
    host.command(.play)
    host.command(.media)
    host.choose(1)
    host.choose(1)
    precondition(host.playing && host.station == nil && host.track == 1)
    host.command(.press)
    precondition(!host.playing)
    host.command(.media)
    host.command(.press)
    host.choose(3)
    precondition(host.playing && host.audioLabel == "AUX" && host.source == "AUX vorn")
    for _ in 0..<30 { host.command(.louder) }
    precondition(host.preferences.volume == 100)
    for _ in 0..<30 { host.command(.quieter) }
    precondition(host.preferences.volume == 0)
    host.command(.voice)
    precondition(!host.notice.isEmpty && host.noticeTime > 0)
    for _ in 0..<24 { host.tick() }
    precondition(host.noticeTime == 0)
}

private func testSignalDisplay() {
    let host = Studio(directory: nil, examples: bundledExamples)
    host.openApp("chavder.grid")
    func grid() -> [String] { host.plugins.rows(host.signals, de: host.de).map { $0.1 } }
    host.v.set(.speed, 160.9344)
    host.v.set(.oil, 0)
    host.v.set(.coolant, -40)
    host.v.set(.boost, 1.25)
    precondition(grid().count == 9 && grid()[0] == "1,25 bar" && grid()[2] == "161 km/h")
    host.preferences.german = false
    host.preferences.imperial = true
    let imperial = grid()
    precondition(imperial[0] == "1.25 bar" && imperial[2] == "100 mph")
    precondition(imperial[3] == "32 °F" && imperial[4] == "-40 °F")
    precondition(host.v.value(.speed) == 160.9344 && host.v.value(.oil) == 0)
    host.changeProfile()
    precondition(host.v.profile == "Basic" && host.preferences.profile == "Basic")
    precondition(grid().suffix(4).allSatisfy { $0 == "—" })
    host.changeProfile()
    for scenario in [Scenario.stale, .missing] {
        host.start(scenario)
        precondition(grid()[3] == "—" && grid()[4] != "—")
    }
    host.start(.reconnect)
    for _ in 0..<29 { host.tick() }
    precondition(grid().allSatisfy { $0 == "—" })
    host.tick()
    precondition(grid().allSatisfy { $0 != "—" })
    precondition(host.log.contains { $0.contains("Data bus reconnected") })
    host.start(.off)
    precondition(host.signals["engine"] == "Off" && host.formatted(.speed) == "0 mph")
    host.v.tick(65)
    precondition(host.clock == "01:05" && host.signals["time"] == host.clock)
}

private func testOverlayPriority() {
    let host = Studio(directory: nil, examples: bundledExamples)
    host.go(.apps)
    host.command(.right)
    host.command(.press)
    func probe() -> [String] { host.plugins.rows(host.signals, de: false).map { $0.1 } }
    host.command(.press)
    precondition(probe() == ["1 / 3", "Press", "1"])
    host.command(.left)
    host.tick()
    host.v.paused = true
    host.tick()
    precondition(host.v.elapsed == 0.1 && probe().last == "1")
    host.v.paused = false
    host.start(.reverse)
    host.v.pdc = true
    host.v.standby = true
    host.tick()
    host.command(.menu)
    precondition(host.v.elapsed == 0 && host.overlay && host.v.reverse && host.v.pdc)
    host.choose(0)
    host.openApp("chavder.grid")
    for input in [Command.nav, .option, .right, .left, .next, .play] { host.command(input) }
    host.tick()
    precondition(host.v.elapsed == 0.1 && !host.playing && host.track == 0)
    precondition(
        host.screen == .apps && host.selection == 1 && host.plugins.active?.id == "chavder.probe")
    precondition(probe().last == "1")
    host.command(.back)
    precondition(host.v.pdc && !host.v.reverse && host.overlay)
    host.command(.back)
    host.tick()
    precondition(!host.overlay && probe().last == "2")
    host.command(.right)
    precondition(probe() == ["1 / 3", "Right", "1"])
    host.start(.pdc)
    precondition(probe()[1] == "Suspended")
    host.command(.press)
    precondition(probe() == ["1 / 3", "Resumed", "1"])
    host.command(.back)
    precondition(host.plugins.active == nil && host.screen == .apps && host.selection == 1)
}

private func testSessionRecovery(in folder: URL) throws {
    let host = Studio(directory: nil, examples: folder)
    precondition(host.plugins.apps.isEmpty && host.log.contains { $0.contains("Example missing") })
    var requests = 0
    host.requestLoad = { requests += 1 }
    host.go(.apps)
    host.command(.press)
    precondition(requests == 1)
    let grid = bundledExamples.appendingPathComponent("grid.json")
    let probe = bundledExamples.appendingPathComponent("probe.json")
    try host.load(grid)
    host.command(.press)
    precondition(host.plugins.active?.id == "chavder.grid")
    try host.load(probe)
    precondition(host.plugins.active?.id == "chavder.grid")
    host.openApp("chavder.probe")
    precondition(host.selection == 1 && host.plugins.active?.id == "chavder.probe")
    let invalid = folder.appendingPathComponent("private-fixture.json")
    try Data("{".utf8).write(to: invalid)
    do {
        try host.load(invalid)
        preconditionFailure("Accepted an invalid app")
    } catch {
        precondition(host.lastURL == probe && host.plugins.active?.id == "chavder.probe")
        precondition(!host.log.joined().contains("private-fixture"))
    }
    host.plugins.send("fault")
    host.tick()
    precondition(host.plugins.active == nil && host.screen == .apps)
    host.command(.press)
    host.command(.press)
    try host.load(probe)
    let values = host.plugins.rows(host.signals, de: false).map { $0.1 }
    precondition(values == ["1 / 3", "Reloaded", "0"])
    host.command(.menu)
    precondition(host.screen == .home && host.plugins.active == nil)
    for i in 0..<150 { host.record("row \(i)") }
    precondition(host.log.count == 120 && host.log.first?.hasSuffix("row 30") == true)
}

private func testSessionPreferences(in folder: URL) throws {
    let location = folder.appendingPathComponent("prefs")
    let url = location.appendingPathComponent("settings.json")
    func launch() -> Studio { Studio(directory: location, examples: bundledExamples) }

    let host = launch()
    host.command(.option)
    host.choose(3)
    for index in 0...4 { host.choose(index) }
    host.command(.louder)
    host.start(.highway)
    host.v.set(.speed, 0)
    let relaunched = launch()
    precondition(host.preferences == relaunched.preferences && relaunched.preferences.volume == 52)
    precondition(
        !relaunched.de && relaunched.night && relaunched.preferences.compact
            && relaunched.preferences.imperial)
    precondition(relaunched.v.profile == "Basic" && relaunched.v.scenario == .highway)
    precondition(relaunched.v.value(.speed) != 0 && relaunched.v.value(.torque) == nil)

    var corrupt = [Data(), Data("{".utf8), Data("{}".utf8)]
    let saved = try Data(contentsOf: url)
    // Legal JSON with excessive whitespace must also be rejected by the file cap.
    corrupt.append(saved + Data(repeating: 32, count: 4096))
    let valid = try JSONSerialization.jsonObject(with: saved) as! [String: Any]
    let invalid: [[String: Any]] = [
        ["version": 2], ["profile": "other"], ["volume": -1], ["volume": 101],
        ["scenario": "unknown"], ["night": "yes"],
    ]
    for patch in invalid {
        corrupt.append(
            try JSONSerialization.data(withJSONObject: valid.merging(patch) { _, rhs in rhs }))
    }
    for data in corrupt {
        try data.write(to: url, options: .atomic)
        let recovered = launch()
        precondition(recovered.preferences == Preferences() && recovered.v.profile == "F30")
        precondition(recovered.log.contains { $0.contains("Invalid settings") })
        let original = try Data(contentsOf: url)
        precondition(data == original)
    }
    let recovered = launch()
    recovered.start(.summer)
    precondition(launch().v.scenario == .summer)
    let blocked = Studio(directory: url, examples: bundledExamples)
    blocked.changeProfile()
    precondition(
        blocked.v.profile == "Basic" && blocked.log.contains { $0.contains("Settings write failed") })
}

private func testExtensionStore(in folder: URL) throws {
    let fm = FileManager.default
    let support = folder.appendingPathComponent("private-application-support")
    let store = support.appendingPathComponent("Extensions")
    let probe = bundledExamples.appendingPathComponent("probe.json")
    let original = try Data(contentsOf: probe)
    let target = store.appendingPathComponent("chavder.probe.json")
    let host = Studio(directory: support)

    func reject(_ action: () throws -> Void) {
        do {
            try action()
            preconditionFailure("Accepted an invalid extension operation")
        } catch {
            precondition(!error.localizedDescription.contains("private-"))
            precondition(!error.localizedDescription.contains(folder.path))
        }
    }

    // Reading the same app for development must leave no installed copy.
    try host.load(probe)
    precondition(Studio(directory: support).plugins.apps.isEmpty)
    try host.installLocal(probe)
    let persisted = try Data(contentsOf: target)
    precondition(persisted == original && host.lastURL == probe)
    host.command(.press)
    host.command(.press)
    precondition(host.plugins.active?.id == "chavder.probe")
    func probePresses() -> String? { host.plugins.rows([:], de: false).last?.1 }
    precondition(probePresses() == "1")

    let alias = folder.appendingPathComponent("private-alias.json")
    try fm.createSymbolicLink(at: alias, withDestinationURL: probe)
    reject { try host.installLocal(alias) }
    reject { try host.install(Data("{".utf8)) }
    reject { try host.install(original + Data(repeating: 32, count: 32_768)) }
    reject { try host.uninstall("../private-application-support") }
    let unchanged = try Data(contentsOf: target)
    precondition(unchanged == original && probePresses() == "1" && host.lastURL == probe)

    // A failed disk write must leave the active session untouched.
    try fm.removeItem(at: target)
    try fm.createDirectory(at: target, withIntermediateDirectories: false)
    reject { try host.install(original) }
    reject { try host.uninstall("chavder.probe") }
    precondition(probePresses() == "1")
    try fm.removeItem(at: target)
    let replacement = Data(
        String(decoding: original, as: UTF8.self)
            .replacingOccurrences(of: "Event Probe", with: "New Probe").utf8)
    try host.install(replacement, from: nil)
    precondition(host.plugins.active?.title == "New Probe" && probePresses() == "0")
    precondition(host.plugins.apps.count == 1 && host.lastURL == nil)

    // Reject invalid JSON, mismatched IDs and symlinks individually without aborting startup.
    let bad = store.appendingPathComponent("private-broken.json")
    try Data("{".utf8).write(to: bad)
    try original.write(to: store.appendingPathComponent("a-wrong-id.json"))
    try fm.createSymbolicLink(
        at: store.appendingPathComponent("alias.json"), withDestinationURL: probe)
    let restored = Studio(directory: support)
    precondition(restored.plugins.apps.map { $0.title } == ["New Probe"])
    precondition(restored.screen == .home && restored.selection == 3 && restored.lastURL == nil)
    precondition(restored.log.filter { $0.contains("App rejected") }.count == 3)
    precondition(!restored.log.joined().contains("private-") && fm.fileExists(atPath: bad.path))
    restored.openApp("chavder.probe")
    try restored.uninstall("chavder.probe")
    precondition(restored.plugins.active == nil && restored.plugins.apps.isEmpty)
    precondition(!fm.fileExists(atPath: target.path) && fm.fileExists(atPath: probe.path))
    precondition(Studio(directory: support).plugins.apps.isEmpty)

    // Full stores still allow same-ID updates. A rejected 17th item must never reach disk.
    let full = folder.appendingPathComponent("limit")
    let bounded = Studio(directory: full)
    func sample(_ index: Int) -> Data {
        Data(
            String(decoding: original, as: UTF8.self)
                .replacingOccurrences(of: "chavder.probe", with: "sample.\(index)").utf8)
    }
    for i in 0..<16 { try bounded.install(sample(i)) }
    try bounded.install(sample(15))
    reject { try bounded.install(sample(16)) }
    precondition(
        !fm.fileExists(atPath: full.appendingPathComponent("Extensions/sample.16.json").path))
    precondition(Studio(directory: full).plugins.apps.count == 16)
    bounded.openApp("sample.15")
    try bounded.uninstall("sample.0")
    precondition(bounded.selection == 14 && bounded.plugins.active?.id == "sample.15")
    try bounded.uninstall("sample.15")
    precondition(bounded.plugins.active == nil && bounded.items.indices.contains(bounded.selection))

    let unsafe = folder.appendingPathComponent("private-alias-root")
    try fm.createDirectory(at: unsafe, withIntermediateDirectories: false)
    try fm.createSymbolicLink(
        at: unsafe.appendingPathComponent("Extensions"), withDestinationURL: store)
    let isolated = Studio(directory: unsafe)
    reject { try isolated.installLocal(probe) }
    precondition(isolated.plugins.apps.isEmpty && !fm.fileExists(atPath: target.path))
}

func testSession() {
    testNavigation()
    testAudioAndPhone()
    testSignalDisplay()
    testOverlayPriority()
    do {
        try testExtensionFlow()
        let fm = FileManager.default
        let folder = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { try? fm.removeItem(at: folder) }
        try testExtensionStore(in: folder)
        try testSessionRecovery(in: folder)
        try testSessionPreferences(in: folder)
    } catch {
        preconditionFailure("Session fixture failed, \(error.localizedDescription)")
    }
}
