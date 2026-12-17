import AppKit

extension Board {
    func inspector() {
        box(area(1004, 89, 352, 675), surface, 14, border: line)
        label(t("Developer panel"), area(1025, 102, 192, 37), 18, white, .semibold)
        button(area(1243, 105, 93, 30), v.profile + "  ▾", size: 13) { self.model.changeProfile() }
        let names = [t("Sensors"), "Apps", "Log"]
        for (i, name) in names.enumerated() {
            let frame = area(1021 + Double(i) * 106, 153, 106, 38)
            let active = i == model.panel
            label(name, frame, 15, active || frame.contains(pointer) ? white : muted, .medium, .center)
            box(area(frame.minX, 190, 106, active ? 2 : 1), active ? amber : line)
            hits.append(
                (
                    frame,
                    {
                        self.model.panel = i
                        self.logOffset = 0
                    }
                ))
        }
        switch model.panel {
        case 0: sensors()
        case 1: applications()
        default: events()
        }
        box(area(1024, 711, 312, 1), line)
        symbol("cpu", area(1024, 719, 23, 36), muted, 15)
        label(
            cpu.map { String(format: "CPU  %.1f%%", $0) } ?? "CPU  —", area(1055, 719, 112, 36), 13,
            muted, .medium, .left, true)
        symbol("memorychip", area(1180, 719, 28, 36), muted, 15)
        label(
            String(format: "RAM  %.1f MiB", ram), area(1215, 719, 121, 36), 13, muted, .medium, .left,
            true)
    }

    func stateText(_ s: Sensor) -> String {
        switch v.status(s) {
        case "stale": return t("Stale")
        case "offline": return "Offline"
        case "missing": return t("Missing")
        case "invalid": return t("Invalid")
        default: return v.overridden(s) ? t("Manual") : t("Simulated")
        }
    }

    private func sensors() {
        for (i, s) in Sensor.allCases.enumerated() where i / 6 == page {
            let y = 206 + Double(i % 6) * 54
            let manual = v.overridden(s)
            let available = v.value(s) != nil
            let val = available ? model.formatted(s) : stateText(s)
            label(s.name(de), area(1026, y, 149, 25), 14, white, .medium)
            label(
                val, area(1173, y, 115, 25), 14, manual || !available ? amber : white, .medium, .right, true
            )
            let status = area(1298, y, 37, 25)
            symbol(v.hidden(s) ? "eye.slash" : "eye", status, v.hidden(s) ? amber : faint, 14)
            hits.append(
                (
                    status,
                    {
                        self.v.hide(s, !self.v.hidden(s))
                        self.model.record("Visibility · " + s.rawValue)
                    }
                ))
            let r = area(1029, y + 26, 255, 21)
            let l = s.range
            let f = ((v.value(s) ?? l.lowerBound) - l.lowerBound) / (l.upperBound - l.lowerBound)
            box(area(r.minX, r.midY - 2, r.width, 4), ink(0x374150), 2)
            if available {
                let col = manual ? amber : ink(0x9aacbf)
                box(area(r.minX, r.midY - 2, r.width * f, 4), col, 2)
                box(circle(r.minX + r.width * f, r.midY, 5), manual ? amber : white, 5)
            }
            sliders.append((r, s))
            let reset = area(1298, y + 26, 37, 22)
            symbol("arrow.counterclockwise", reset, manual ? amber : faint, 12)
            hits.append(
                (
                    reset,
                    {
                        self.v.set(s, nil)
                        self.model.record("Automatic · " + s.rawValue)
                    }
                ))
        }
        let next = page == 0 ? t("More sensors") : t("First sensors")
        button(area(1025, 535, 310, 31), next + (page == 0 ? "   1 / 2   →" : "   2 / 2   ←"), size: 13) {
            self.page = 1 - self.page
        }
        let toggles: [(String, Bool, () -> Void)] = [
            (t("Ignition"), v.ignition, { self.v.ignition.toggle() }),
            (t("Engine"), v.engine, { self.v.engine.toggle() }),
            (t("Phone"), v.phone, { self.v.phone.toggle() }),
            (t("Data"), v.connected, { self.v.connected.toggle() }),
            (
                t("Camera"), v.reverse,
                {
                    self.v.ignition = true
                    self.v.reverse.toggle()
                }
            ),
            (
                "PDC", v.pdc,
                {
                    self.v.ignition = true
                    self.v.pdc.toggle()
                }
            ),
        ]
        for (i, option) in toggles.enumerated() {
            let r = area(1025 + Double(i % 2) * 160, 582 + Double(i / 2) * 40, 150, 33)
            box(r, r.contains(pointer) ? raised : deep, 7)
            box(circle(r.minX + 15, r.midY, 3.5), option.1 ? mint : faint, 3.5)
            label(option.0, area(r.minX + 28, r.minY, 87, 33), 14, white, .regular)
            box(area(r.maxX - 37, r.minY + 10, 26, 13), option.1 ? ink(0x297967) : line, 6.5)
            box(circle(r.maxX - (option.1 ? 18 : 30), r.midY, 5), option.1 ? mint : muted, 5)
            hits.append(
                (
                    r,
                    {
                        option.2()
                        self.model.record("Toggle · " + option.0)
                    }
                ))
        }
    }

    private func applications() {
        button(area(1025, 212, 310, 40), t("Add extension"), icon: "plus", active: true) {
            self.pickApp()
        }
        button(area(1025, 263, 310, 34), t("Show all in menu"), icon: "square.grid.2x2") {
            if !self.model.overlay { self.model.go(.apps) }
        }
        let apps = model.plugins.apps
        let last = max(0, apps.count - 5)
        for (i, app) in apps.suffix(5).enumerated() {
            let y = 318 + Double(i) * 52
            let r = area(1025, y, 310, 46)
            let active = app.id == model.plugins.active?.id
            box(r, r.contains(pointer) ? raised : deep, 7)
            label(app.title(de: de), area(1036, y + 3, 252, 22), 14, active ? amber : white, .semibold)
            label(app.id, area(1036, y + 24, 252, 18), 12, muted)
            symbol(active ? "circle.fill" : "play.fill", area(1295, y, 31, 46), active ? mint : muted, 13)
            hits.append((r, { self.model.openApp(app.id) }))
        }
        if last > 0 { label("+\(last) " + t("in menu"), area(1026, 573, 276, 24), 13, muted) }
        button(area(1025, 605, 310, 38), t("Reload last file"), icon: "arrow.clockwise") {
            if let url = self.model.lastURL { self.load(url) } else { self.pickApp() }
        }
        button(area(1025, 654, 150, 38), t("Close"), icon: "xmark") { self.model.plugins.close() }
        button(area(1185, 654, 150, 38), t("Test fault"), icon: "exclamationmark.triangle") {
            if self.model.plugins.active != nil {
                self.model.plugins.send("fault")
                self.model.go(.home)
                self.model.announce(self.t("Test app stopped"))
            } else {
                self.model.announce(self.t("Open an app first"))
            }
        }
    }

    private func events() {
        let log = model.log
        let end = max(0, log.count - logOffset)
        for (i, entry) in log.prefix(end).suffix(14).enumerated() {
            let y = 207 + Double(i) * 31
            label(
                entry, area(1025, y, 309, 29), 13,
                entry.contains("rejected") || entry.contains("fault") ? amber : muted, .medium, .left, true)
        }
        button(area(1025, 653, 46, 38), icon: "chevron.up") {
            self.logOffset = min(max(0, log.count - 14), self.logOffset + 10)
        }
        button(area(1079, 653, 46, 38), icon: "chevron.down") {
            self.logOffset = max(0, self.logOffset - 10)
        }
        button(area(1135, 653, 200, 38), t("Save log"), icon: "square.and.arrow.down") {
            let picker = NSSavePanel()
            picker.nameFieldStringValue = "Chavder-session.log"
            if picker.runModal() == .OK, let url = picker.url {
                do {
                    try log.joined(separator: "\n").write(to: url, atomically: true, encoding: .utf8)
                } catch { self.model.record("Log export failed") }
            }
        }
    }
}
