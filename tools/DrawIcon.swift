import AppKit

// Rebuild the app icon from original geometry. Angles start at twelve o'clock.
private let center = NSPoint(x: 512, y: 518)

private func color(_ rgb: Int, alpha: CGFloat = 1) -> NSColor {
    NSColor(
        srgbRed: CGFloat(rgb >> 16 & 255) / 255,
        green: CGFloat(rgb >> 8 & 255) / 255,
        blue: CGFloat(rgb & 255) / 255, alpha: alpha)
}

private func circle(_ radius: CGFloat, offset: CGFloat = 0) -> NSBezierPath {
    NSBezierPath(
        ovalIn: NSRect(
            x: center.x - radius, y: center.y - radius + offset,
            width: 2 * radius, height: 2 * radius))
}

private func polar(_ radius: CGFloat, _ degrees: CGFloat) -> NSPoint {
    let a = degrees * .pi / 180
    return NSPoint(x: center.x + radius * sin(a), y: center.y + radius * cos(a))
}

private func tick(_ r1: CGFloat, _ r2: CGFloat, _ angle: CGFloat) -> NSBezierPath {
    let path = NSBezierPath()
    path.move(to: polar(r1, angle))
    path.line(to: polar(r2, angle))
    return path
}

private func arc(_ radius: CGFloat, _ start: CGFloat, _ end: CGFloat) -> NSBezierPath {
    let path = NSBezierPath()
    path.appendArc(
        withCenter: center, radius: radius, startAngle: 90 - start,
        endAngle: 90 - end, clockwise: true)
    return path
}

extension NSBezierPath {
    fileprivate func paint(_ rgb: Int, _ alpha: CGFloat = 1) {
        color(rgb, alpha: alpha).setFill()
        fill()
    }

    fileprivate func finish(_ tones: [Int], _ angle: CGFloat = -90) {
        NSGradient(colors: tones.map { color($0) })?.draw(in: self, angle: angle)
    }

    fileprivate func outline(_ width: CGFloat, _ rgb: Int, _ alpha: CGFloat = 1) {
        lineCapStyle = .round
        lineWidth = width
        color(rgb, alpha: alpha).setStroke()
        stroke()
    }
}

private func drawDial(size: Int) {
    let compact = size <= 64
    let tiny = size <= 32
    let tile = NSBezierPath(
        roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824),
        xRadius: 188, yRadius: 188)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowOffset = NSSize(width: 0, height: -19)
    shadow.shadowBlurRadius = 28
    shadow.shadowColor = color(0x000008, alpha: 0.44)
    shadow.set()
    tile.paint(0x060c18)
    NSGraphicsContext.restoreGraphicsState()

    tile.finish([0x384554, 0x18202d, 0x070c17], -71)
    tile.outline(3, 0x8497a7, 0.33)
    NSGraphicsContext.saveGraphicsState()
    tile.addClip()
    // Recess, engraved graduations and illuminated track.
    circle(330, offset: -24).finish([0x0b121a, 0x060b13, 0x35404d])
    circle(325).paint(0x030711)
    circle(323).outline(4, 0x01050b)
    if !tiny {
        let limit = compact ? 120 : 140
        for angle in stride(from: -limit, through: limit, by: compact ? 40 : 10) {
            let major = compact || angle % 40 == 0
            tick(345, major ? 372 : 356, CGFloat(angle))
                .outline(compact ? 14 : (major ? 9 : 5), major ? 0xb9c7d7 : 0x596877)
        }
    }
    let position: CGFloat = 40
    let track = arc(304, -140, 140)
    let lit = arc(304, -140, position)
    track.outline(tiny ? 47 : 24, 0x374150)
    for width in stride(from: 132, through: 26, by: -3) {
        let falloff = CGFloat(width - 26) / 106
        lit.outline(CGFloat(width), 0xff5800, 0.058 * pow(1 - falloff, 3))
    }
    lit.outline(tiny ? 47 : (compact ? 34 : 24), 0xff630c)
    lit.outline(tiny ? 22 : (compact ? 16 : 10), 0xffac37)

    // The knurled outer sleeve sits just below the chamfered top plate.
    circle(273, offset: -18).paint(0x00020a)
    circle(267).finish([0xdde8f3, 0x576275, 0x202c3b, 0x9caab5, 0x263244], -47)
    if !compact {
        for angle in stride(from: 0, to: 360, by: size < 256 ? 6 : 3) {
            tick(245, 263, CGFloat(angle)).outline(6, 0x09111e, 0.82)
            tick(245, 263, CGFloat(angle) + 1.3).outline(3, 0xe9f7ff, 0.7)
        }
    }
    circle(247).paint(0x101927)
    circle(241).finish([0x6d8294, 0xf0f5ff, 0x748697, 0xdce9f5, 0x71879f], -47)
    circle(235).outline(3, 0xffffff, 0.8)
    circle(tiny ? 200 : 217).paint(0x080f1c)
    let face = circle(tiny ? 192 : 209)
    face.finish([0x667587, 0x273242, 0x0d1523, 0x47566b], -61)
    if !compact {
        for r in stride(from: 6, to: 209, by: 4) {
            circle(CGFloat(r)).outline(1.3, 0xd1e4ff, 0.09)
            circle(CGFloat(r + 2)).outline(1.3, 0x000714, 0.23)
        }
        face.outline(3, 0x9faebe, 0.55)
    }
    // A recessed, illuminated indicator aligns with the active end of the arc.
    let marker = tick(tiny ? 65 : 105, 190, position)
    marker.outline(tiny ? 84 : 48, 0x09111b)
    for width in stride(from: 88, through: 32, by: -3) {
        marker.outline(CGFloat(width), 0xff7725, 0.02 * (1 - CGFloat(width - 32) / 56))
    }
    marker.outline(tiny ? 67 : (compact ? 45 : 30), 0xff720a)
    marker.outline(tiny ? 29 : 14, 0xffc15c)
    NSGraphicsContext.restoreGraphicsState()
}

private func png(size: Int) throws -> Data {
    guard
        let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
            isPlanar: false, colorSpaceName: .deviceRGB,
            bytesPerRow: 0, bitsPerPixel: 0),
        let context = NSGraphicsContext(bitmapImageRep: bitmap)
    else {
        throw CocoaError(.fileWriteUnknown)
    }
    NSGraphicsContext.saveGraphicsState()
    defer { NSGraphicsContext.restoreGraphicsState() }
    NSGraphicsContext.current = context
    let scale = CGFloat(size) / 1024
    context.cgContext.scaleBy(x: scale, y: scale)
    drawDial(size: size)
    guard let bytes = bitmap.representation(using: .png, properties: [:]) else {
        throw CocoaError(.fileWriteUnknown)
    }
    return bytes
}

guard CommandLine.arguments.count == 2, CommandLine.arguments[1].hasSuffix(".iconset") else {
    FileHandle.standardError.write(Data("Usage: swift tools/DrawIcon.swift output.iconset\n".utf8))
    exit(2)
}
let output = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
for base in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let suffix = scale == 2 ? "@2x" : ""
        let name = "icon_\(base)x\(base)\(suffix).png"
        try png(size: base * scale).write(to: output.appendingPathComponent(name), options: .atomic)
    }
}
