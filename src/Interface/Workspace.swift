import AppKit

extension Board {
    func button(
        _ r: R, _ text: String = "", icon: String = "", active: Bool = false, size: Double = 14,
        action: @escaping () -> Void
    ) {
        let over = r.contains(pointer)
        box(
            r, active ? ink(0x51362b) : over ? ink(0x354153) : raised, 8,
            border: active ? ink(0x9c5e3a) : ink(0x36404d))
        let color = active ? amber : white
        if !icon.isEmpty {
            let frame = text.isEmpty ? r.insetBy(dx: 5, dy: 5) : area(r.minX + 8, r.minY, 24, r.height)
            symbol(icon, frame, color, 16)
        }
        let left: Double = icon.isEmpty ? 0 : 25
        if !text.isEmpty {
            label(
                text, area(r.minX + left, r.minY, r.width - left - 2, r.height), size, color, .medium,
                .center)
        }
        hits.append((r, action))
    }

    func drawWorkspace() {
        box(area(0, 0, 1380, 68), surface)
        box(area(0, 67, 1380, 1), line)
        mark(x: 25, y: 23)
        label("Chavder", area(67, 0, 115, 68), 21, white, .bold)
        box(area(167, 22, 1, 24), line)
        label("CIC Studio", area(185, 0, 139, 68), 18, muted, .medium)
        let pick = area(420, 14, 242, 40)
        box(pick, raised, 8, border: line)
        symbol("point.3.connected.trianglepath.dotted", area(431, 14, 27, 40), amber, 17)
        label(v.scenario.name(de), area(468, 14, 154, 40), 15, white, .medium)
        symbol("chevron.down", area(626, 14, 28, 40), muted, 13)
        hits.append((pick, scenarios))
        button(area(673, 14, 42, 40), icon: v.paused ? "play.fill" : "pause.fill", active: true) {
            self.v.paused.toggle()
        }
        button(area(724, 14, 42, 40), icon: "arrow.counterclockwise") {
            self.model.start(self.v.scenario)
        }
        label(model.clock, area(787, 14, 115, 40), 16, muted, .medium, .left, true)
        button(area(1065, 14, 48, 40), de ? "DE" : "EN") { self.model.preferences.german.toggle() }
        button(
            area(1123, 14, 42, 40), icon: model.night ? "moon.fill" : "sun.max.fill", active: model.night
        ) { self.model.preferences.night.toggle() }
        button(area(1175, 14, 42, 40), icon: "questionmark.circle") { self.showHelp = true }
        button(area(1227, 14, 129, 40), "Screenshot", icon: "camera") { self.saveShot() }
        box(circle(30, 95, 4), v.standby || v.paused ? amber : mint, 4)
        label(
            v.standby ? "STANDBY" : v.paused ? t("PAUSED") : "SIMULATION", area(44, 79, 115, 32), 12,
            white, .semibold)
        label("CIC HIGH   /   " + v.profile, area(158, 79, 210, 32), 13, muted, .medium)
        if model.noticeTime > 0 {
            label(model.notice, area(380, 79, 388, 32), 14, amber, .medium, .center)
        }
        label(
            model.preferences.compact ? "800 × 480   ▾" : "1280 × 480   ▾", area(826, 79, 151, 32), 14,
            muted, .medium, .right)
        hits.append((area(826, 78, 158, 36), { self.model.preferences.compact.toggle() }))
        displayPanel()
        controller()
        wheel()
        inspector()
        box(area(0, 784, 1380, 1), line)
        symbol("terminal", area(24, 790, 24, 34), muted)
        label(model.log.last ?? "", area(60, 790, 621, 34), 14, muted, .medium, .left, true)
        label(
            t("↑ ↓   Rotate      ↵   Push      Esc   Back"), area(704, 790, 410, 34), 13, faint,
            .regular, .right)
        label("v0.1.0-rc.2   ·   macOS", area(1148, 790, 208, 34), 13, muted, .medium, .right)
    }

    private func controller() {
        box(area(24, 500, 583, 264), surface, 14, border: line)
        label(t("iDrive controller"), area(46, 512, 230, 33), 17, white, .semibold)
        label(t("Drag or scroll"), area(344, 512, 240, 33), 13, muted, .regular, .right)
        let options: [(String, Command)] = [
            ("MENU", .menu), ("NAV", .nav), ("TEL", .tel), ("BACK", .back), ("OPTION", .option),
            ("RADIO", .radio),
        ]
        for (i, pair) in options.enumerated() {
            let r = area(i < 3 ? 46 : 443, 565 + Double(i % 3) * 52, 142, 42)
            button(r, pair.0, size: 13) { self.run(pair.1) }
        }
        button(area(46, 720, 142, 30), "CD / MEDIA", size: 12) { self.run(.media) }
        button(area(443, 720, 142, 30), icon: "power", active: v.standby) { self.v.standby.toggle() }
        button(area(200, 635, 30, 38), icon: "chevron.left") { self.run(.left) }
        button(area(402, 635, 30, 38), icon: "chevron.right") { self.run(.right) }
        let x = knob.x
        let y = knob.y
        box(circle(x, y + 3, 80), ink(0x090d13), 80)
        grad(circle(x, y, 76), ink(0x8e99a7), ink(0x394252), 76)
        box(circle(x, y, 74), ink(0x12161b), 74)
        func polar(_ radius: Double, _ angle: Double) -> P {
            P(x: x + radius * sin(angle), y: y - radius * cos(angle))
        }
        for i in 0..<100 {
            let a = Double(i) * Double.pi / 50 + rotation
            stroke(
                polar(64, a), polar(72, a), i % 5 == 0 ? ink(0xc3cad3) : ink(0x667281), i % 5 == 0 ? 1.8 : 1
            )
        }
        grad(circle(x, y, 63), ink(0xd7dfe7), ink(0x4d5765), 63, 65)
        box(circle(x, y, 58), ink(0x080c10), 58)
        grad(circle(x, y, 55), ink(0x414955), ink(0x171d24), 55)
        stroke(polar(46, rotation), polar(56, rotation), amber, 4)
        label("PUSH", circle(x, y, 40), 15, white, .bold, .center)
    }

    private func wheel() {
        box(area(627, 500, 357, 264), surface, 14, border: line)
        label(t("Steering wheel"), area(650, 512, 248, 33), 17, white, .semibold)
        symbol("steeringwheel", area(927, 512, 35, 33), muted, 20)
        box(area(649, 560, 311, 52), deep, 8)
        symbol("music.note", area(659, 566, 33, 40), amber, 17)
        label(model.source, area(701, 560, 176, 52), 15, white, .medium)
        label(
            model.playing ? t("Playing") : t("Paused"), area(879, 560, 68, 52), 13,
            model.playing ? mint : muted, .medium, .right)
        let items: [(String, Command)] = [
            ("backward.fill", .previous), (model.playing ? "pause.fill" : "play.fill", .play),
            ("forward.fill", .next), ("phone", .tel), ("mic", .voice),
        ]
        for (i, pair) in items.enumerated() {
            button(area(649 + Double(i) * 64, 629, 55, 43), icon: pair.0) { self.run(pair.1) }
        }
        button(area(649, 697, 44, 40), icon: "speaker.minus") { self.run(.quieter) }
        button(area(916, 697, 44, 40), icon: "speaker.plus") { self.run(.louder) }
        box(area(708, 715, 150, 5), line, 2.5)
        box(area(708, 715, Double(model.preferences.volume) * 1.5, 5), amber, 2.5)
        label("\(model.preferences.volume)", area(864, 697, 36, 40), 14, white, .medium, .right, true)
    }

    func helpPanel() {
        box(area(0, 0, 1380, 830), ink(0x020306, 0.74))
        box(area(366, 155, 648, 520), surface, 16, border: line)
        label(t("Controls"), area(406, 180, 520, 45), 25, white, .semibold)
        symbol("xmark", area(940, 185, 40, 40))
        let keys = [
            ("↑ ↓  ·  ← →", t("Rotate   ·   Back or select")),
            ("Return  /  Esc", t("Select or return")),
            ("M  /  O", t("Menu or options")),
            ("N  /  T  /  R  /  D", "Navigation, Tel, Radio, Media"),
            ("P  /  + −", t("Playback and volume")),
            ("B  /  Space", t("Standby or pause simulation")),
            ("S  /  L", t("Screenshot or load a JSON app")),
            ("H  /  ?", t("Show these controls")),
            ("⌃ ⌘ F", t("Toggle full screen")),
        ]
        for (i, pair) in keys.enumerated() {
            let y = 236 + Double(i) * 42
            label(pair.0, area(406, y, 165, 40), 16, amber, .semibold)
            label(pair.1, area(570, y, 420, 40), 16, white)
        }
        label(t("Click to dismiss"), area(405, 618, 566, 31), 14, muted, .medium, .center)
    }
}
