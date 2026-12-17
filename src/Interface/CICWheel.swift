import AppKit

/// The hub uses a 100-point radius in a top-down coordinate space.
func drawCICWheel(center: NSPoint, radius: Double, glyph: String, tint: NSColor) {
    guard radius.isFinite, radius > 0, let c = NSGraphicsContext.current?.cgContext else { return }
    c.saveGState()
    defer { c.restoreGState() }
    c.translateBy(x: center.x, y: center.y)
    c.scaleBy(x: radius / 100, y: radius / 100)
    c.setShouldAntialias(true)
    c.setLineCap(.round)
    c.setLineJoin(.round)
    Hub.drawHousing(c, tint: tint, compact: glyph == "plus")
    Hub.drawMark(c, glyph)
}

private enum Hub {
    private static func metal(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1) -> CGColor {
        CGColor(srgbRed: r, green: g, blue: b, alpha: a)
    }

    private static func ramp(_ stops: [(Double, CGColor)]) -> CGGradient? {
        let locations = stops.map { CGFloat($0.0) }
        return CGGradient(
            colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
            colors: stops.map { $0.1 } as CFArray, locations: locations)
    }

    private static let bezel = ramp([
        (0, metal(0.86, 0.84, 0.95)), (0.12, metal(0.57, 0.58, 0.71)),
        (0.28, metal(0.26, 0.28, 0.38)), (0.47, metal(0.09, 0.11, 0.17)),
        (0.78, metal(0.048, 0.057, 0.09)), (1, metal(0.09, 0.10, 0.15)),
    ])
    private static let glint = ramp([
        (0, metal(1, 0.97, 1, 0.87)), (0.45, metal(0.97, 0.93, 1, 0.47)),
        (1, metal(0.85, 0.87, 1, 0)),
    ])
    private static let lip = ramp([
        (0, metal(0.01, 0.015, 0.03)), (0.45, metal(0.08, 0.1, 0.15)),
        (1, metal(0.55, 0.57, 0.66)),
    ])
    private static let glass = ramp([
        (0, metal(0.18, 0.20, 0.27)), (0.25, metal(0.09, 0.105, 0.16)),
        (0.68, metal(0.032, 0.04, 0.073)), (1, metal(0.045, 0.053, 0.09)),
    ])

    private static func disk(_ radius: Double) -> CGRect {
        CGRect(x: -radius, y: -radius, width: radius * 2, height: radius * 2)
    }

    static func drawHousing(_ c: CGContext, tint: NSColor, compact: Bool) {
        c.setFillColor(metal(0.015, 0.021, 0.036))
        c.setShadow(offset: .zero, blur: 4, color: tint.withAlphaComponent(0.35).cgColor)
        c.fillEllipse(in: disk(100))
        c.setShadow(offset: .zero, blur: 0, color: nil)
        c.setLineWidth(2)
        c.setStrokeColor(tint.withAlphaComponent(compact ? 0.23 : 0.46).cgColor)
        c.strokeEllipse(in: disk(99))

        // Light rolls off toward the lower edge. The inner lip reflects the opposite edge.
        func layer(_ radius: Double, _ gradient: CGGradient?, slope: Double = 0) {
            guard let gradient else { return }
            c.saveGState()
            c.addEllipse(in: disk(radius))
            c.clip()
            c.drawLinearGradient(
                gradient, start: CGPoint(x: slope, y: -radius), end: CGPoint(x: -slope, y: radius),
                options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            if slope != 0, let glint {
                c.drawRadialGradient(
                    glint, startCenter: CGPoint(x: 27, y: -83), startRadius: 0,
                    endCenter: CGPoint(x: 25, y: -82), endRadius: 62, options: [])
            }
            c.restoreGState()
        }
        if !compact {
            layer(96.5, bezel, slope: 22)
            layer(81, lip)
        }
        layer(compact ? 94 : 78.5, glass)
    }

    static func drawMark(_ c: CGContext, _ name: String) {
        let color = metal(0.96, 0.965, 0.99)
        c.setFillColor(color)
        c.setStrokeColor(color)
        c.setLineWidth(4.5)
        func point(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }
        func trace(_ points: CGPoint..., closed: Bool = false, fill: Bool = false) {
            c.addLines(between: points)
            if closed { c.closePath() }
            c.drawPath(using: fill ? .fill : .stroke)
        }
        switch name {
        case "navigation":
            c.move(to: point(-13, 26))
            c.addCurve(to: point(-38, -3), control1: point(-27, 21), control2: point(-38, 12))
            c.addCurve(to: point(0, -33), control1: point(-38, -20), control2: point(-21, -33))
            c.addCurve(to: point(36, 8), control1: point(24, -33), control2: point(46, -15))
            c.strokePath()
            trace(point(-1, -8), point(34, 24), point(0, 35), closed: true)
            trace(point(4, 18), point(13, 29), point(3, 32), fill: true)
        case "media":
            trace(point(-16, 20), point(-16, -24), point(29, -35), point(29, 10))
            trace(point(-16, -24), point(29, -35), point(29, -24), point(-16, -13), fill: true)
            for x in [-30.0, 15.0] {
                c.fillEllipse(in: CGRect(x: x - 12, y: x < 0 ? 13 : 3, width: 28, height: 20))
            }
        case "radio":
            c.fillEllipse(in: disk(6))
            for r in [21.0, 36.0] {
                for angle in [0.0, Double.pi] {
                    c.addArc(
                        center: .zero, radius: r, startAngle: angle - 0.85,
                        endAngle: angle + 0.85, clockwise: false)
                    c.strokePath()
                }
            }
            trace(point(-12, 36), point(0, 3), point(12, 36), closed: true)
        case "phone":
            c.move(to: point(-30, -30))
            c.addCurve(to: point(29, 31), control1: point(-54, -13), control2: point(11, 54))
            c.addLine(to: point(36, 19))
            c.addLine(to: point(16, 6))
            c.addLine(to: point(6, 15))
            c.addQuadCurve(to: point(-15, -6), control: point(-7, 8))
            c.addLine(to: point(-7, -16))
            c.addLine(to: point(-19, -36))
            c.closePath()
            c.strokePath()
        case "office":
            c.addPath(
                CGPath(
                    roundedRect: CGRect(x: -37, y: -26, width: 74, height: 52),
                    cornerWidth: 4, cornerHeight: 4, transform: nil))
            c.strokePath()
            trace(point(-35, -22), point(0, 5), point(35, -22))
            trace(point(-35, 23), point(-10, -2))
            trace(point(35, 23), point(10, -2))
        case "connected":
            c.rotate(by: 0.26)
            c.setLineWidth(3.6)
            c.strokeEllipse(in: disk(37))
            c.strokeEllipse(in: CGRect(x: -16, y: -37, width: 32, height: 74))
            for y in [-16.0, 0.0, 16.0] {
                let x = y == 0 ? 37.0 : 33.0
                c.move(to: point(-x, y))
                c.addQuadCurve(to: point(x, y), control: point(0, y + 8))
                c.strokePath()
            }
        case "vehicle":
            trace(
                point(-38, 23), point(-38, 4), point(-28, -6), point(-20, -23),
                point(20, -23), point(28, -6), point(38, 4), point(38, 23), closed: true)
            trace(point(-28, -6), point(28, -6))
            trace(point(-9, 15), point(9, 15))
            for side in [-1.0, 1.0] {
                trace(point(side * 28, 6), point(side * 19, 8))
                c.fill(CGRect(x: side * 29 - 6, y: 23, width: 12, height: 8))
            }
        case "settings":
            c.strokeEllipse(in: disk(13))
            var outline: [CGPoint] = []
            for tooth in 0..<8 {
                for (offset, r) in [(-0.25, 28.0), (-0.14, 37.0), (0.14, 37.0), (0.25, 28.0)] {
                    let a = Double(tooth) * .pi / 4 + offset
                    outline.append(point(r * cos(a), r * sin(a)))
                }
            }
            c.addLines(between: outline)
            c.closePath()
            c.strokePath()
        case "back", "both":
            c.setFillColor(metal(0.50, 0.53, 0.62, 0.92))
            trace(point(-65, 0), point(-40, -12), point(-40, 12), fill: true)
            if name == "both" {
                trace(point(65, 0), point(40, -12), point(40, 12), fill: true)
            }
        case "plus":
            c.setLineWidth(17)
            c.setStrokeColor(metal(0.61, 0.63, 0.72, 0.75))
            c.move(to: point(-39, 0))
            c.addLine(to: point(39, 0))
            c.move(to: point(0, -39))
            c.addLine(to: point(0, 39))
            c.strokePath()
        default: break
        }
    }
}
