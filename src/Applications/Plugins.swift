import Foundation

private enum ManifestError: String, LocalizedError {
    case file = "Select a readable, regular JSON file up to 32 KiB."
    case structure = "Expected a chavder.app/1 manifest with 1 to 8 pages of 1 to 9 cells."
    case identity = "Use a lowercase ASCII app ID up to 48 bytes."
    case text = "Check titles, labels and translations for length or invalid characters."
    case source = "Unknown signal or counter in a cell."
    case capacity = "All 16 app slots are in use."
    case storage = "Cannot update the local extension store."
    case missing = "Unknown extension."

    var errorDescription: String? { rawValue }
}

/// An app is a finite collection of display bindings. No manifest field names executable code.
struct TestApp {
    let id: String
    let title: String
    private let titleDE: String?
    fileprivate let pages: [[Cell]]

    func title(de: Bool) -> String { de ? (titleDE ?? title) : title }

    fileprivate struct Cell {
        let source: String
        let label: String
        let labelDE: String?
    }

    private static let sources: Set<String> = [
        "speed", "rpm", "boost", "oil", "coolant", "transmission", "battery", "rail",
        "intake", "torque", "ambient", "phone", "engine", "time", "scenario",
        "@page", "@last", "@ticks", "@presses",
    ]

    private static func text(_ value: Any?, limit: Int) throws -> String {
        guard let string = value as? String, !string.isEmpty,
            string.utf8.count <= 4 * limit, string.count <= limit,
            string == string.trimmingCharacters(in: .whitespacesAndNewlines),
            string.rangeOfCharacter(from: CharacterSet.controlCharacters.union(.newlines)) == nil
        else { throw ManifestError.text }
        return string
    }

    fileprivate static let limit = 32 * 1024

    fileprivate init(_ data: Data) throws {
        guard (1...Self.limit).contains(data.count) else { throw ManifestError.file }
        guard String(data: data, encoding: .utf8) != nil,
            let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
            Set(root.keys).isSubset(of: ["schema", "id", "title", "titleDE", "pages"]),
            root["schema"] as? String == "chavder.app/1",
            let rawPages = root["pages"] as? [[[String: Any]]],
            (1...8).contains(rawPages.count)
        else { throw ManifestError.structure }

        guard let key = root["id"] as? String, key.utf8.count <= 48,
            key.range(of: #"\A[a-z][a-z0-9]*(?:[._-][a-z0-9]+)*\z"#, options: .regularExpression) != nil
        else { throw ManifestError.identity }

        id = key
        title = try Self.text(root["title"], limit: 24)
        titleDE = try root["titleDE"].map { try Self.text($0, limit: 24) }
        pages = try rawPages.map { page in
            guard (1...9).contains(page.count) else { throw ManifestError.structure }
            return try page.map { field in
                guard Set(field.keys).isSubset(of: ["source", "label", "labelDE"])
                else { throw ManifestError.structure }
                guard let source = field["source"] as? String, Self.sources.contains(source)
                else { throw ManifestError.source }
                return Cell(
                    source: source, label: try Self.text(field["label"], limit: 16),
                    labelDE: try field["labelDE"].map { try Self.text($0, limit: 16) })
            }
        }
    }
}

/// The store only accepts IDs after manifest validation. Never use a source filename as a destination.
private struct ExtensionStore {
    let root: URL

    private func folder(create: Bool) throws -> URL? {
        let fm = FileManager.default
        guard root.isFileURL, (root.host ?? "").isEmpty else { throw ManifestError.storage }
        let extensions = root.appendingPathComponent("Extensions", isDirectory: true)
        for directory in [root, extensions] {
            if !fm.fileExists(atPath: directory.path) {
                guard create else { return nil }
                try fm.createDirectory(at: directory, withIntermediateDirectories: true)
            }
            guard
                try fm.attributesOfItem(atPath: directory.path)[.type] as? FileAttributeType
                    == .typeDirectory
            else { throw ManifestError.storage }
        }
        return extensions
    }

    func files() throws -> [URL] {
        guard let folder = try folder(create: false) else { return [] }
        return try FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]
        ).filter { $0.pathExtension == "json" }.sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    func update(_ id: String, data: Data?) throws {
        guard let folder = try folder(create: data != nil) else { return }
        let url = folder.appendingPathComponent(id + ".json")
        let fm = FileManager.default
        if fm.fileExists(atPath: url.path) {
            guard try fm.attributesOfItem(atPath: url.path)[.type] as? FileAttributeType == .typeRegular
            else { throw ManifestError.storage }
            if data == nil { try fm.removeItem(at: url) }
        }
        try data?.write(to: url, options: .atomic)
    }
}

/// Access from the host's UI thread. The host owns the event clock and supplies formatted values.
final class Plugins {
    private struct Session {
        let app: TestApp
        var suspended = false
        var page = 0
        var ticks = 0
        var presses = 0
        var last = ("Opened", "Geöffnet")
    }

    private(set) var apps: [TestApp] = []
    private var session: Session?
    var active: TestApp? { session?.app }
    var log: ((String) -> Void)?

    private let store: ExtensionStore?
    init(directory: URL? = nil) {
        store = directory.map { ExtensionStore(root: $0) }
    }

    private func read(_ source: URL) throws -> Data {
        // A reloaded URL can still cache the size and file type from its previous read.
        var url = source
        url.removeAllCachedResourceValues()
        let limit = TestApp.limit
        guard url.isFileURL, (url.host ?? "").isEmpty, url.pathExtension.lowercased() == "json",
            let info = try? url.resourceValues(forKeys: [
                .isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey,
            ]),
            info.isRegularFile == true, info.isSymbolicLink == false, let size = info.fileSize,
            (1...limit).contains(size), let file = try? FileHandle(forReadingFrom: url)
        else { throw ManifestError.file }
        defer { try? file.close() }
        guard let data = try? file.read(upToCount: limit + 1), data.count == size
        else { throw ManifestError.file }
        return data
    }

    func restore() {
        guard let store else { return }
        do {
            for url in try store.files() {
                if apps.count == 16 {
                    log?("Extension limit reached. Additional files skipped.")
                    break
                }
                let id = url.deletingPathExtension().lastPathComponent
                // Ignore invalid files without modifying or removing the originals.
                _ = try? register(expectedID: id) { try read(url) }
            }
        } catch { log?("Extension store unavailable.") }
    }

    @discardableResult func load(_ url: URL) throws -> String {
        try register { try read(url) }
    }

    func installLocal(_ url: URL) throws -> String {
        try register(persist: true) { try read(url) }
    }

    func install(_ data: Data) throws -> String {
        try register(persist: true) { data }
    }

    private func register(
        expectedID: String? = nil, persist: Bool = false, input: () throws -> Data
    ) throws -> String {
        do {
            let data = try input()
            let candidate = try TestApp(data)
            if let expectedID, candidate.id != expectedID { throw ManifestError.identity }
            let index = apps.firstIndex { $0.id == candidate.id }
            guard index != nil || apps.count < 16 else { throw ManifestError.capacity }
            // Validate and commit to disk before replacing an active session.
            if persist { try store?.update(candidate.id, data: data) }
            if let index {
                apps[index] = candidate
                if let current = session, current.app.id == candidate.id {
                    session = Session(
                        app: candidate, suspended: current.suspended, last: ("Reloaded", "Neu geladen"))
                }
                log?("Test app reloaded.")
            } else {
                apps.append(candidate)
                log?("Test app loaded.")
            }
            return candidate.id
        } catch {
            let reason = (error as? ManifestError) ?? .storage
            log?("App rejected. " + reason.rawValue)
            throw reason
        }
    }

    func uninstall(_ id: String) throws {
        guard let index = apps.firstIndex(where: { $0.id == id }) else { throw ManifestError.missing }
        do { try store?.update(id, data: nil) } catch {
            log?("Extension removal failed.")
            throw ManifestError.storage
        }
        if active?.id == id { close() }
        apps.remove(at: index)
        log?("Extension removed.")
    }

    func open(_ id: String) {
        guard let app = apps.first(where: { $0.id == id }) else {
            log?("Unknown test app.")
            return
        }
        guard session?.app.id != id else { return }
        let switching = session != nil
        session = Session(app: app)
        log?(switching ? "Test app switched." : "Test app opened.")
    }

    func close() {
        guard session != nil else { return }
        session = nil
        log?("Test app closed.")
    }

    func send(_ event: String) {
        guard var current = session else { return }
        switch event {
        case "fault":
            session = nil
            log?("Simulated fault. Test app stopped.")
            return
        case "suspend" where !current.suspended:
            current.suspended = true
            current.last = ("Suspended", "Pausiert")
        case "resume" where current.suspended:
            current.suspended = false
            current.last = ("Resumed", "Fortgesetzt")
        case _ where current.suspended:
            return
        case "left", "right":
            let count = current.app.pages.count
            let delta = event == "left" ? -1 : 1
            current.page = (current.page + delta + count) % count
            current.last = delta < 0 ? ("Left", "Links") : ("Right", "Rechts")
        case "press":
            current.presses = min(999_999, current.presses + 1)
            current.last = ("Press", "Druck")
        case "tick":
            current.ticks = min(999_999, current.ticks + 1)
        default:
            return
        }
        session = current
        if event != "tick" { log?("Test app event " + event + ".") }
    }

    func rows(_ values: [String: String], de: Bool) -> [(String, String)] {
        guard let current = session else { return [] }
        return current.app.pages[current.page].map { field in
            let value: String
            switch field.source {
            case "@page": value = "\(current.page + 1) / \(current.app.pages.count)"
            case "@last": value = de ? current.last.1 : current.last.0
            case "@ticks": value = String(current.ticks)
            case "@presses": value = String(current.presses)
            default:
                let supplied = values[field.source] ?? ""
                value = supplied.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "—" : supplied
            }
            return (de ? (field.labelDE ?? field.label) : field.label, value)
        }
    }
}
