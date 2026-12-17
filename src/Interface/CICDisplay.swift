import AppKit

private let lettering = ink(0xf6f5f5)
private let faded = ink(0xafb3c5)
private let red = ink(0xe94c52)

private func cicText(_ text: String, _ r: R, _ size: Double = 36, _ color: Color = lettering) {
    let font = NSFont(name: "HelveticaNeue", size: size) ?? NSFont.systemFont(ofSize: size, weight: .medium)
    let paragraph = NSMutableParagraphStyle()
    paragraph.lineBreakMode = .byTruncatingTail
    let attrs: [NSAttributedString.Key: Any] = [
        .font: font, .foregroundColor: color, .paragraphStyle: paragraph, .strokeWidth: -1.0, .kern: 0.35,
    ]
    let h = ceil((text as NSString).size(withAttributes: attrs).height)
    NSGraphicsContext.saveGraphicsState()
    let transform = NSAffineTransform()
    transform.translateX(by: r.minX, yBy: r.midY - h / 2)
    transform.scaleX(by: 0.91, yBy: 1)
    transform.concat()
    (text as NSString).draw(in: area(0, 0, r.width / 0.91, h + 2), withAttributes: attrs)
    NSGraphicsContext.restoreGraphicsState()
}

private func jack(x: Double, y: Double, color: Color) {
    NSGraphicsContext.saveGraphicsState()
    let transform = NSAffineTransform()
    transform.translateX(by: x, yBy: y)
    transform.rotate(byDegrees: 43)
    transform.concat()
    box(area(-5.3, -9, 10.6, 20), color, 2)
    box(area(-3, -14, 6, 6), color, 1)
    stroke(P(x: 0, y: -11), P(x: 0, y: -18), color, 2)
    stroke(P(x: 0, y: 9), P(x: 0, y: 17), color, 3)
    NSGraphicsContext.restoreGraphicsState()
}

private func tone(_ page: Screen) -> Color {
    switch page {
    case .navigation, .version: return ink(0x5cdda8)
    case .phone: return ink(0x73c2ce)
    case .connected: return ink(0x62a6ed)
    case .media, .external, .music: return ink(0xdcb491)
    case .radio: return ink(0xff9a5c)
    case .office: return ink(0xcba6dd)
    case .vehicle, .signals: return ink(0xed715c)
    default: return ink(0xa3b2cc)
    }
}

private func curve(
    _ x: Double, _ color: Color, _ width: Double, extent: Double = 31, start: Double = 0, end: Double = 480
) {
    let path = NSBezierPath()
    for i in 0...48 {
        let y = start + (end - start) * Double(i) / 48
        let dx = extent * pow((y - 260) / 250, 2)
        let point = P(x: x - dx, y: y)
        if i == 0 { path.move(to: point) } else { path.line(to: point) }
    }
    path.lineWidth = width
    color.setStroke()
    path.stroke()
}

private func spine(_ x: Double, _ hue: Color, _ glyph: String, radius: Double = 60) {
    curve(x, hue.withAlphaComponent(0.15), 19)
    curve(x - 2, hue.withAlphaComponent(0.47), 10)
    curve(x, hue, 5)
    curve(x + 2, ink(0xffffff, 0.42), 1.5)
    box(circle(x, 264, radius + 10), hue.withAlphaComponent(0.44), radius + 10)
    drawCICWheel(center: P(x: x, y: 264), radius: radius, glyph: glyph, tint: hue)
}

private func fan(_ hue: Color) {
    let clip = NSBezierPath()
    clip.move(to: P(x: 0, y: 0))
    clip.line(to: P(x: 400, y: 0))
    clip.curve(to: P(x: 410, y: 480), controlPoint1: P(x: 450, y: 140), controlPoint2: P(x: 452, y: 320))
    clip.line(to: P(x: 0, y: 480))
    clip.close()
    NSGraphicsContext.saveGraphicsState()
    clip.addClip()
    box(area(0, 0, 460, 480), ink(0x030711))
    let colors = [hue.withAlphaComponent(0.27), hue.withAlphaComponent(0.1), hue.withAlphaComponent(0)]
    NSGradient(colors: colors)?.draw(
        fromCenter: P(x: 286, y: 341), radius: 0, toCenter: P(x: 286, y: 341), radius: 311, options: [])
    for i in -3...27 {
        let f = Double(i) / 20
        let x = 25 + Double(i) * 24
        let p = CGMutablePath()
        p.move(to: P(x: 1 + f * 75, y: 137 + f * 35))
        p.addCurve(
            to: P(x: x, y: 500), control1: P(x: 40 + f * 176, y: 196), control2: P(x: 65 + f * 321, y: 321))
        let opacity = max(0.02, 0.92 - abs(f - 0.64) * 1.47)
        for width in [11.0, 3.8, 1.3] {
            NSGraphicsContext.saveGraphicsState()
            let context = NSGraphicsContext.current!.cgContext
            context.addPath(p)
            context.setLineWidth(width)
            context.replacePathWithStrokedPath()
            context.clip()
            let tint = width < 2 ? ink(0xeefffa) : hue
            let a = opacity * (width > 5 ? 0.11 : (width < 2 ? 0.43 : 0.72))
            NSGradient(colors: [
                tint.withAlphaComponent(0), tint.withAlphaComponent(a * 0.4), tint.withAlphaComponent(a),
                tint.withAlphaComponent(a * 0.77),
            ])?.draw(from: P(x: 0, y: 129), to: P(x: 0, y: 484), options: [])
            NSGraphicsContext.restoreGraphicsState()
        }
    }
    NSGraphicsContext.restoreGraphicsState()
}

extension Board {
    private func region(_ r: R, _ action: @escaping () -> Void) {
        let d = display
        hits.append(
            (
                area(
                    d.minX + r.minX * d.width / 1280, d.minY + r.minY * 0.75, r.width * d.width / 1280,
                    r.height * 0.75), action
            ))
    }

    private func focus(x: Double, y: Double, w: Double, h: Double, from hub: Double, radius: Double) {
        let cy = 264.0
        let theta = atan2(y - cy, x - hub - 12)
        let anchor = P(x: hub + cos(theta) * radius, y: cy + sin(theta) * radius)
        let r = area(x, y - h / 2, w, h)
        grad(r, ink(0xffffff, 0.172), ink(0x555769, 0.02))
        let outline = NSBezierPath(roundedRect: r, xRadius: 2, yRadius: 2)
        outline.move(to: P(x: x, y: y))
        outline.line(to: P(x: x - 13, y: y))
        outline.line(to: anchor)
        outline.lineWidth = 2.8
        red.setStroke()
        outline.stroke()
        box(circle(anchor.x, anchor.y, 4), red, 4)
        box(circle(anchor.x, anchor.y, 1.7), ink(0xffb3a5), 1.7)
    }

    private func header(_ x: Double, _ text: String, _ color: Color, icon: String, compact: Bool = false) {
        let end: Double = compact ? 715 : 1280
        grad(area(x, 0, end - x, 55), ink(0x535363, 0.35), ink(0x070b14, 0.1))
        grad(area(x, 0, end - x, 6), color.withAlphaComponent(0.55), ink(0x9093a5, 0.05))
        box(area(x, 55, end - x, 1), ink(0xa8adc6, 0.25))
        symbol(icon, area(x + 17, 7, 49, 39), color, 30)
        cicText(text, area(x + 82, 1, compact ? 460 : 355, 54), 31, color)
        if !compact { statusBar(x < 250 ? 855 : 793, color) }
    }
    private func statusBar(_ x: Double, _ color: Color) {
        let mins = (15 * 60 + 17 + Int(v.elapsed) / 60) % 1440
        grad(area(x, 5, 125, 48), ink(0x060811, 0.17), ink(0x070b13, 0.51))
        box(area(x, 6, 1, 43), ink(0xcdd1dc, 0.15))
        cicText(String(format: "%02d:%02d", mins / 60, mins % 60), area(x + 23, 3, 118, 52), 30, color)
        if model.audioLabel == "AUX" {
            jack(x: x + 218, y: 28, color: color)
        } else {
            symbol("music.note", area(x + 197, 8, 42, 37), color, 27)
        }
        cicText(model.audioLabel, area(x + 248, 3, 1280 - x - 256, 51), 30, color)
    }

    func drawCIC() {
        NSGraphicsContext.saveGraphicsState()
        let tr = NSAffineTransform()
        tr.translateX(by: display.minX, yBy: display.minY)
        tr.scaleX(by: display.width / 1280, yBy: 0.75)
        tr.concat()
        defer { NSGraphicsContext.restoreGraphicsState() }
        if bootTicks > 0 {
            drawIgnition()
            return
        }
        grad(area(0, 0, 1280, 480), ink(0x202231), ink(0x080c16))
        grad(area(0, 0, 1280, 480), ink(0x01050c, 0.58), ink(0x33394c, 0.1), 0, 0)
        let screen = model.screen
        let hue = tone(screen)
        switch screen {
        case .home: homeMenu()
        case .external: external(hue)
        case .version: mapVersion(hue)
        default: submenu(hue)
        }
        if model.noticeTime > 0 && !studioMode {
            box(area(266, 406, 890, 65), ink(0x080b12, 0.97), 2, border: hue)
            cicText(model.notice, area(287, 408, 844, 61), 28)
        }
    }

    private func homeMenu() {
        let page = model.pages[model.selection]
        let hue = tone(page)
        if fans[page] == nil {
            fans[page] = NSImage(size: NSSize(width: 456, height: 480), flipped: true) { _ in
                fan(hue)
                return true
            }
        }
        fans[page]?.draw(
            in: area(0, 0, 456, 480), from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true,
            hints: nil)
        header(408, model.title(.home), faded, icon: "list.bullet.rectangle")
        let hub = 434.0
        spine(hub, hue, page.rawValue, radius: 71)
        for (i, str) in model.items.enumerated() {
            let y = 93 + Double(i) * 50
            box(area(500, y + 24, 780, 1), ink(0xb7bdcd, 0.105))
            if i == model.selection {
                grad(area(552, y - 24, 728, 48), ink(0xd4d3e2, 0.11), ink(0x535766, 0))
                focus(x: 564, y: y, w: 660, h: 47, from: hub, radius: 72)
            }
            cicText(str, area(602, y - 24, 632, 48), 36)
            region(area(533, y - 25, 746, 50)) { self.model.choose(i) }
        }
        region(circle(434, 264, 75)) { self.run(.press) }
    }

    private func mapVersion(_ hue: Color) {
        let x = 172.0
        let names = [
            "speaker.slash", "video.slash", "sparkles", "sun.max", "exclamationmark.triangle", "circle.dotted",
            "location", "magnifyingglass",
        ]
        for (i, name) in names.enumerated() {
            symbol(name, area(20, 68 + Double(i) * 50, 48, 42), ink(0x535c72), 29)
        }
        curve(98, ink(0x233145), 11, extent: 24)
        header(140, "Version", hue, icon: "location.circle")
        spine(x, hue, "back")
        curve(1248, ink(0x555c6a, 0.6), 4, extent: 24, start: 68)
        for (i, text) in model.items.enumerated() {
            cicText(text, area(272, 71 + Double(i) * 58, 973, 55), 36, hue)
        }
        region(area(0, 0, 1280, 480)) { self.run(.back) }
    }

    private func externalRows(start: Double, width: Double, enabled: Bool) {
        let rows = model.externalItems
        let icons = [
            "cable.connector", "externaldrive", "wave.3.right.circle", "headphones", "externaldrive.badge.plus",
        ]
        for (i, text) in rows.enumerated() {
            let y = 90 + Double(i) * 55
            let color = i < 3 ? ink(0x74788a) : lettering
            if enabled && model.selection == i {
                focus(x: start, y: y, w: width, h: 48, from: 431, radius: 58)
            }
            if i == model.externalIndex { symbol("checkmark", area(start + 11, y - 20, 34, 40), white, 25) }
            if i == 3 {
                jack(x: start + 72, y: y, color: color)
            } else {
                symbol(icons[i], area(start + 48, y - 20, 50, 40), color, 28)
            }
            cicText(
                text, area(start + (enabled ? 143 : 114), y - 23, width - (enabled ? 145 : 114), 46),
                enabled ? 34 : 31, color)
            if enabled { region(area(start, y - 27, width, 54)) { self.model.choose(i) } }
        }
        box(area(start + 8, 281, width - 12, 1), ink(0x777a8a, 0.5))
    }

    private func external(_ hue: Color) {
        NSGraphicsContext.saveGraphicsState()
        NSBezierPath(rect: area(0, 0, 425, 480)).addClip()
        header(34, model.title(.media), ink(0x575967), icon: "music.note.list", compact: true)
        for (i, row) in model.mediaItems.enumerated() {
            cicText(row, area(226, 68 + Double(i) * 54, 326, 50), 34, ink(0x373c4e))
        }
        symbol("checkmark", area(189, 179, 32, 41), ink(0x535669), 23)
        NSGraphicsContext.restoreGraphicsState()
        header(400, model.title(.external), hue, icon: "music.note.list")
        spine(431, hue, "both", radius: 56)
        externalRows(start: 505, width: 657, enabled: true)
        edge(hue)
        region(area(0, 0, 491, 480)) { self.run(.back) }
    }

    private func edge(_ hue: Color) {
        curve(1230, ink(0x65687a, 0.4), 4, extent: 27, start: 65)
        drawCICWheel(center: P(x: 1230, y: 264), radius: 25, glyph: "plus", tint: hue.withAlphaComponent(0.6))
        region(area(1195, 220, 85, 87)) { self.run(.option) }
    }

    private func submenu(_ hue: Color) {
        let section = model.screen
        let connected = section == .connected
        let icon: [Screen: String] = [
            .media: "music.note.list", .radio: "radio", .phone: "phone", .connected: "globe",
            .office: "envelope", .navigation: "location.circle", .vehicle: "car", .apps: "square.grid.2x2",
            .music: "music.note", .settings: "gearshape", .options: "list.bullet",
        ]
        let split = !model.preferences.compact
        let x: Double = 79
        let rows = model.items
        let selected = model.selection
        let right = split ? 644.0 : 1180.0
        header(x - 28, model.title(section), hue, icon: icon[section] ?? "list.bullet", compact: split)
        spine(x, hue, "both", radius: 55)
        region(area(0, 0, 138, 480)) { self.run(.back) }
        let count = connected ? 6 : 8
        let from = max(0, min(selected - 3, rows.count - count))
        if connected { cicText(de ? "BMW Dienste" : "BMW services", area(181, 62, right - 185, 53), 35, hue) }
        let pitch: Double = connected ? 56 : 51
        for (i, row) in rows.enumerated() where i >= from && i < from + count {
            let y: Double = (connected ? 145 : 91) + Double(i - from) * pitch
            if i == selected { focus(x: 161, y: y, w: right - 161, h: 46, from: x, radius: 55) }
            if (section == .media && model.mediaIndex == i) || (connected && model.connectedIndex == i) {
                symbol("checkmark", area(172, y - 20, 39, 41), white, 25)
            }
            cicText(row, area(219, y - 24, right - 226, 48), row.count > 23 ? 29 : 34)
            region(area(152, y - 24, right - 149, 49)) { self.model.choose(i) }
        }
        if !split {
            edge(hue)
            return
        }
        curve(665, ink(0xbcc0ce, 0.8), 3, extent: 26, start: 66, end: 285)
        curve(717, hue.withAlphaComponent(0.34), 5, extent: 31)
        drawCICWheel(center: P(x: 717, y: 264), radius: 30, glyph: section.rawValue, tint: hue)
        grad(area(748, 0, 532, 480), ink(0x0c101b, 0.37), ink(0x171d2d, 0.26))
        let title = rows.indices.contains(selected) ? rows[selected] : ""
        cicText(title, area(776, 2, 298, 54), 28, faded)
        let minute = (15 * 60 + 17 + Int(v.elapsed) / 60) % 1440
        cicText(String(format: "%02d:%02d", minute / 60, minute % 60), area(1097, 3, 133, 52), 29, faded)
        if section == .media && selected == 2 {
            externalRows(start: 758, width: 454, enabled: false)
        } else {
            var detail = ""
            switch section {
            case .connected:
                cicText(de ? "Dienst starten" : "Start service", area(799, 69, 387, 53), 31, faded)
                detail =
                    v.phone
                    ? (de ? "Dienst nicht verfügbar." : "Service unavailable.")
                    : (de ? "Kein Telefon vorhanden." : "No telephone connected.")
                if !v.phone {
                    cicText(
                        de ? "Im Bluetooth-Menü anmelden." : "Pair via Bluetooth.", area(791, 295, 428, 51), 29,
                        faded)
                }
            case .radio, .media, .music: detail = model.source
            case .phone: detail = model.signals["phone"] ?? ""
            case .navigation:
                detail = selected == 0 ? "ECE   ·   PREMIUM" : (model.guided ? "450 m" : t("Demo route"))
            case .apps:
                detail = selected < model.plugins.apps.count ? model.plugins.apps[selected].id : "chavder.app/1"
            case .signals: detail = model.formatted(Sensor.allCases[selected])
            case .options:
                let options = [
                    "JSON   /   GitHub", String(model.plugins.apps.count), "⇥   Tab", model.title(.settings),
                ]
                detail = options.indices.contains(selected) ? options[selected] : title
            default: detail = title
            }
            if !connected { symbol(icon[section] ?? "slider.horizontal.3", area(921, 122, 116, 94), hue, 65) }
            cicText(detail, area(791, 247, 421, 49), 30, lettering)
        }
        box(area(738, 0, 542, 480), ink(0x040712, 0.45))
        region(area(695, 59, 498, 421)) { self.run(.east) }
        edge(hue)
    }
}
