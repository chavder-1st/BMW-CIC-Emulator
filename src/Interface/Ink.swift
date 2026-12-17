import AppKit

typealias R = NSRect
typealias P = NSPoint
typealias Color = NSColor

func ink(_ rgb: Int, _ alpha: Double = 1) -> Color {
    Color(
        srgbRed: Double(rgb >> 16 & 255) / 255, green: Double(rgb >> 8 & 255) / 255,
        blue: Double(rgb & 255) / 255, alpha: alpha)
}

let white = ink(0xf1f4fa)
let muted = ink(0xa1adbe)
let faint = ink(0x8996a9)
let amber = ink(0xff9a53)
let mint = ink(0x6ce1bd)
let line = ink(0x313947)
let surface = ink(0x191f29)
let raised = ink(0x242c38)
let deep = ink(0x10141b)

func box(_ rect: R, _ color: Color, _ radius: Double = 0, border: Color? = nil) {
    let path = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
    color.setFill()
    path.fill()
    if let border {
        border.setStroke()
        path.lineWidth = 1
        path.stroke()
    }
}
func grad(_ r: R, _ a: Color, _ b: Color, _ radius: Double = 0, _ angle: Double = 90) {
    NSGradient(starting: a, ending: b)?.draw(
        in: NSBezierPath(roundedRect: r, xRadius: radius, yRadius: radius), angle: angle)
}
func stroke(_ a: P, _ b: P, _ color: Color, _ width: Double = 1) {
    let p = NSBezierPath()
    p.move(to: a)
    p.line(to: b)
    p.lineWidth = width
    p.lineCapStyle = .round
    color.setStroke()
    p.stroke()
}
func label(
    _ str: String, _ r: R, _ size: Double = 14, _ col: Color = white,
    _ weight: NSFont.Weight = .regular,
    _ alignment: NSTextAlignment = .left, _ mono: Bool = false
) {
    let style = NSMutableParagraphStyle()
    style.alignment = alignment
    style.lineBreakMode = .byTruncatingTail
    let font =
        mono
        ? NSFont.monospacedDigitSystemFont(ofSize: size, weight: weight)
        : NSFont.systemFont(ofSize: size, weight: weight)
    let attrs: [NSAttributedString.Key: Any] = [
        .font: font, .foregroundColor: col, .paragraphStyle: style,
    ]
    let h = ceil((str as NSString).size(withAttributes: attrs).height)
    (str as NSString).draw(
        in: R(x: r.minX, y: r.midY - h / 2, width: r.width, height: h + 1), withAttributes: attrs)
}
// Only built-in glyph names enter this main-thread cache.
private struct SymbolKey: Hashable {
    let name: String
    let size: Double
    let color: Color
}
private var symbols = [SymbolKey: NSImage]()
func symbol(_ name: String, _ r: R, _ color: Color = white, _ size: Double = 16) {
    let key = SymbolKey(name: name, size: size, color: color)
    if symbols[key] == nil {
        let config = NSImage.SymbolConfiguration(pointSize: size, weight: .medium).applying(
            .init(paletteColors: [color]))
        symbols[key] = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
            .withSymbolConfiguration(config)
    }
    guard let image = symbols[key] else { return }
    let s = min(1, min(r.width / image.size.width, r.height / image.size.height))
    image.draw(
        in: R(
            x: r.midX - image.size.width * s / 2, y: r.midY - image.size.height * s / 2,
            width: image.size.width * s, height: image.size.height * s), from: .zero,
        operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
}
func area(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> R {
    R(x: x, y: y, width: w, height: h)
}
func circle(_ x: Double, _ y: Double, _ radius: Double) -> R {
    area(x - radius, y - radius, radius * 2, radius * 2)
}

func mark(x: Double, y: Double) {
    for i in 0..<3 {
        let start = x + Double(i) * 9
        let p = NSBezierPath()
        p.move(to: P(x: start, y: y + 22))
        p.line(to: P(x: start + 9, y: y))
        p.line(to: P(x: start + 15, y: y))
        p.line(to: P(x: start + 6, y: y + 22))
        p.close()
        (i == 0 ? amber : i == 1 ? ink(0xff7840) : white).setFill()
        p.fill()
    }
}
