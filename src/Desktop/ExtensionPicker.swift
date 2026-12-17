import AppKit
import UniformTypeIdentifiers

extension Board {
    func problem(_ error: Error) {
        let detail =
            (error as? Repository.Failure)?.message(de: de) ?? (error as? LocalizedError)?.errorDescription
            ?? (de ? "Datei oder Ordner nicht lesbar." : "Cannot read file or folder.")
        model.record("Import · " + detail)
        model.panel = 2
        logOffset = 0
        let alert = NSAlert()
        alert.messageText = de ? "Erweiterung nicht geladen" : "Extension unavailable"
        alert.informativeText =
            detail + "\n\n"
            + (de
                ? "Das Projekt braucht eine kompatible chavder.app.json im Hauptordner. Native Programme und Firmware werden nicht ausgeführt."
                : "The project needs a compatible chavder.app.json at its root. The host cannot run native programs or firmware.")
        alert.runModal()
        needsDisplay = true
    }

    @objc func pickApp() {
        guard !importing else { return }
        bootTicks = 0
        let sheet = NSAlert()
        sheet.messageText = model.t("Add extension")
        sheet.informativeText =
            de
            ? "Öffentliches GitHub-Projekt oder direkter JSON-Link. Nur die Erweiterungsdatei wird abgerufen. Gleiche App-IDs ersetzen die bisherige Version."
            : "Public GitHub project or direct JSON link. Only the extension manifest is downloaded. Matching app IDs replace the installed version."
        let address = NSTextField(frame: area(0, 0, 410, 26))
        address.placeholderString = "https://github.com/owner/project"
        sheet.accessoryView = address
        sheet.addButton(withTitle: de ? "Von GitHub laden" : "Fetch from GitHub")
        sheet.addButton(withTitle: de ? "Datei oder Ordner …" : "File or folder …")
        sheet.addButton(withTitle: de ? "Abbrechen" : "Cancel")
        sheet.window.initialFirstResponder = address
        switch sheet.runModal() {
        case .alertFirstButtonReturn:
            let text = address.stringValue
            importing = true
            model.record("GitHub · Requesting manifest")
            model.announce(de ? "Erweiterung wird geprüft …" : "Checking extension …")
            needsDisplay = true
            Task { @MainActor in
                defer { importing = false }
                do {
                    let bytes = try await Repository.fetch(text)
                    try model.install(bytes, from: nil)
                    model.record("GitHub · Validated extension")
                    installed()
                } catch { problem(error) }
            }
        case .alertSecondButtonReturn:
            let panel = NSOpenPanel()
            panel.canChooseDirectories = true
            panel.canChooseFiles = true
            panel.allowedContentTypes = [.json, .folder]
            if panel.runModal() == .OK, let url = panel.url { load(url) }
        default: break
        }
    }

    private func installed() {
        model.panel = 1
        model.announce(t("App loaded"))
        needsDisplay = true
    }
    func load(_ url: URL) {
        bootTicks = 0
        do {
            let folder = (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true
            try model.installLocal(folder ? url.appendingPathComponent("chavder.app.json") : url)
            installed()
        } catch { problem(error) }
    }

    @objc func removeApp() {
        let alert = NSAlert()
        let apps = model.plugins.apps
        if apps.isEmpty {
            alert.messageText = de ? "Keine Erweiterungen installiert" : "No extensions installed"
            alert.runModal()
            return
        }
        let pick = NSPopUpButton(frame: area(0, 0, 380, 29))
        for app in apps { pick.addItem(withTitle: app.title(de: de) + "  ·  " + app.id) }
        alert.messageText = de ? "Erweiterung entfernen?" : "Remove extension?"
        alert.informativeText =
            de ? "Nur die installierte Kopie wird entfernt." : "Only the installed copy will be removed."
        alert.accessoryView = pick
        alert.addButton(withTitle: de ? "Entfernen" : "Remove")
        alert.addButton(withTitle: de ? "Abbrechen" : "Cancel")
        if alert.runModal() == .alertFirstButtonReturn && apps.indices.contains(pick.indexOfSelectedItem) {
            do {
                try model.uninstall(apps[pick.indexOfSelectedItem].id)
                model.clampSelection()
                model.announce(de ? "Erweiterung entfernt" : "Extension removed")
            } catch {
                model.record("Could not remove extension")
                model.announce(de ? "Entfernen fehlgeschlagen" : "Could not remove extension")
            }
            needsDisplay = true
        }
    }
}
