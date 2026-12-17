import AppKit
import CoreText

// The type is set locally, so the launch screen needs no image or font asset.
private let ignitionTitle: CGPath = {
    let path = CGMutablePath()
    let font = CTFontCreateWithName("HelveticaNeue-Bold" as CFString, 120, nil)
    var x: CGFloat = 473
    let widths: [CGFloat] = [84, 103, 121]
    for (index, unit) in "BMW".utf16.enumerated() {
        var code = unit
        var glyph: CGGlyph = 0
        guard CTFontGetGlyphsForCharacters(font, &code, &glyph, 1),
            let shape = CTFontCreatePathForGlyph(font, glyph, nil)
        else { continue }
        let bounds = shape.boundingBoxOfPath
        let sx = widths[index] / bounds.width
        let sy = 99 / bounds.height
        path.addPath(
            shape,
            transform: CGAffineTransform(
                a: sx, b: 0, c: 0, d: -sy, tx: x - bounds.minX * sx, ty: 289 + bounds.minY * sy))
        x += widths[index] + (index == 0 ? 16 : 10)
    }
    return path
}()

private func lightFloor(_ ctx: CGContext) {
    // All streaks share a vanishing point. The red light dissipates softly at the sides.
    ctx.saveGState()
    let tones = [ink(0xde354b, 0.9), ink(0xb81932, 0.62), ink(0x940a20, 0)]
    guard
        let glow = CGGradient(
            colorsSpace: nil, colors: tones.map(\.cgColor) as CFArray,
            locations: [0, 0.38, 1])
    else {
        ctx.restoreGState()
        return
    }
    ctx.translateBy(x: 649, y: 347)
    ctx.rotate(by: 0.22)
    ctx.scaleBy(x: 408, y: 116)
    ctx.setAlpha(0.19)
    ctx.drawRadialGradient(
        glow, startCenter: .zero, startRadius: 0, endCenter: .zero,
        endRadius: 1, options: [])
    ctx.restoreGState()

    for i in -13...17 {
        let n = CGFloat(i)
        let base = 646 + 39 * n
        let strength = exp(-pow((n - 4) / 7.4, 2))
        let top = 184 + n * 1.5
        let origin = CGPoint(x: 332, y: top)
        let tip = CGPoint(x: base, y: 480)
        let colors = [
            ink(0x590616, 0), ink(0xa51c31, 0.28 * strength),
            ink(0xd7374b, 0.93 * strength), ink(0xb4213d, 0.29 * strength),
        ]
        guard
            let light = CGGradient(
                colorsSpace: nil, colors: colors.map(\.cgColor) as CFArray,
                locations: [0, 0.28, 0.52, 1])
        else { continue }
        for width: CGFloat in [7, 1.6] {
            ctx.saveGState()
            ctx.setAlpha(width > 2 ? 0.1 : 1)
            ctx.move(to: origin)
            ctx.addLine(to: CGPoint(x: base - width, y: 480))
            ctx.addLine(to: CGPoint(x: base + width, y: 480))
            ctx.closePath()
            ctx.clip()
            ctx.drawLinearGradient(light, start: origin, end: tip, options: [.drawsAfterEndLocation])
            ctx.restoreGState()
        }
    }
}

/// Static ignition frame in the display's flipped 1280 × 480 coordinate space.
func drawIgnition() {
    guard let ctx = NSGraphicsContext.current?.cgContext else { return }
    ctx.saveGState()
    defer { ctx.restoreGState() }
    let display = CGRect(x: 0, y: 0, width: 1280, height: 480)
    ctx.clip(to: display)
    ctx.setFillColor(NSColor.black.cgColor)
    ctx.fill(display)
    lightFloor(ctx)
    ctx.addPath(ignitionTitle)
    ctx.setStrokeColor(ink(0x131016).cgColor)
    ctx.setLineWidth(4)
    ctx.strokePath()
    ctx.addPath(ignitionTitle)
    ctx.clip()
    let metal = [0xf1effc, 0xd9d9e8, 0xe9e9f9, 0xa2a3b8, 0x6a6e83, 0x878ea1]
    if let gradient = CGGradient(
        colorsSpace: nil, colors: metal.map { ink($0).cgColor } as CFArray,
        locations: [0, 0.15, 0.35, 0.64, 0.95, 1])
    {
        ctx.drawLinearGradient(
            gradient, start: CGPoint(x: 640, y: 190),
            end: CGPoint(x: 640, y: 289), options: [])
    }
    ctx.addPath(ignitionTitle)
    ctx.setStrokeColor(ink(0xe4e8f4, 0.44).cgColor)
    ctx.setLineWidth(2.5)
    ctx.strokePath()
}
