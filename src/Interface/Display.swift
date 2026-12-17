import AppKit

extension Board {
    func displayPanel() {
        let d = display
        box(area(23, 119, 962, 362), ink(0x040608), 9, border: line)
        NSGraphicsContext.saveGraphicsState()
        NSBezierPath(rect: d).addClip()
        grad(d, model.night ? ink(0x191c24) : ink(0x29394d), ink(0x090d14))
        if v.standby {
            box(d, ink(0x050608))
            symbol("power", area(d.midX - 30, 235, 60, 55), amber, 34)
            label(
                t("Standby   ·   Push to wake"), area(d.minX, 305, d.width, 38), 19, muted, .medium, .center
            )
            hits.append((d, { self.run(.press) }))
        } else if model.plugins.active == nil && !v.reverse && !v.pdc {
            drawCIC()
        } else {
            let plugin = model.plugins.active
            let title =
                v.reverse
                ? t("Rear camera")
                : v.pdc ? t("Parking sensors") : plugin?.title(de: de) ?? model.title(model.screen)
            box(area(d.minX, 120, d.width, 48), ink(0x080c13, 0.6))
            box(area(d.minX + 2, 134, 4, 20), amber)
            if plugin != nil || model.screen != .home || model.overlay {
                symbol("chevron.left", area(d.minX + 13, 128, 20, 32), amber, 17)
                hits.append((area(d.minX, 120, d.width * 0.52, 48), { self.run(.back) }))
            }
            label(title, area(d.minX + 38, 120, d.width * 0.56 - 42, 48), 21, white, .semibold)
            let x = d.maxX
            symbol(model.playing ? "waveform" : "speaker.slash", area(x - 235, 129, 28, 30), muted)
            symbol(
                v.phone ? "iphone" : "iphone.slash", area(x - 198, 129, 26, 30), v.phone ? white : faint)
            stroke(P(x: x - 156, y: 136), P(x: x - 156, y: 152), line)
            label("SIM", area(x - 140, 120, 40, 48), 14, amber, .semibold)
            let minutes = (15 * 60 + 17 + Int(v.elapsed) / 60) % 1440
            label(
                String(format: "%02d:%02d", minutes / 60, minutes % 60), area(x - 88, 120, 63, 48), 19,
                white, .medium, .right, true)
            box(area(d.minX, 167, d.width, 1), ink(0x7d91a7, 0.4))
            if v.reverse || v.pdc { parking() } else if plugin != nil { appGrid() }
        }
        if model.night { box(d, ink(0x06030b, 0.18)) }
        NSGraphicsContext.restoreGraphicsState()
    }

    private func appGrid() {
        let cells = model.plugins.rows(model.signals, de: de)
        let cols = min(cells.count, 3)
        guard cols > 0 else { return }
        let rows = (cells.count + cols - 1) / cols
        let w = (Double(display.width) - 32) / Double(cols)
        let h = 288 / Double(rows)
        for (i, field) in cells.enumerated() {
            let x = Double(display.minX) + 16 + Double(i % cols) * w
            let y = 180 + Double(i / cols) * h
            let r = area(x + 3, y + 3, w - 6, h - 6)
            box(r, ink(0x101821, 0.81), 6, border: ink(0x405063))
            label(field.0, area(x + 16, r.midY - 34, w - 32, 24), 16, muted, .medium)
            let font: Double = field.1.count > 13 ? 17 : model.preferences.compact ? 22 : 30
            label(
                field.1, area(x + 16, r.midY - 8, w - 32, 42), font, field.1 == "—" ? amber : white,
                .semibold, .left, true)
            box(area(x + 17, r.maxY - 3, min(42, w * 0.18), 3), amber, 1)
        }
        hits.append((area(display.minX, 169, display.width, 310), { self.run(.press) }))
    }

    private func parking() {
        let d = display
        let cx = d.midX
        grad(area(d.minX, 168, d.width, 312), ink(0x0d1521), ink(0x333e4b))
        for i in 0..<8 {
            let y = 234 + Double(i * i) * 4
            box(area(d.minX, y, d.width, 1), ink(0xffffff, 0.11))
        }
        for i in -5...5 {
            stroke(
                P(x: cx + Double(i) * 36, y: 234), P(x: cx + Double(i) * 108, y: 480), ink(0xffffff, 0.09))
        }
        for side in [-1.0, 1.0] {
            for i in 0..<3 {
                let y = 249 + Double(i) * 56
                let dx = 80 + Double(i) * 40
                let color = [mint, amber, ink(0xff5d54)][i]
                stroke(P(x: cx + side * dx, y: y), P(x: cx + side * (dx + 37), y: y + 52), color, 4)
                stroke(P(x: cx + side * dx, y: y), P(x: cx + side * (dx - 21), y: y), color, 4)
            }
        }
        let distance = 0.9 + 0.55 * sin(v.elapsed)
        let text =
            (v.reverse ? t("Simulated camera") : "PDC") + String(format: "   ·   %.1f m", distance)
        label(text, area(d.minX, 182, d.width, 34), 20, white, .semibold, .center)
        label(t("BACK   ·   Dismiss"), area(d.minX, 435, d.width, 33), 15, white, .medium, .center)
        hits.append((area(d.minX, 169, d.width, 310), { self.run(.back) }))
    }
}
