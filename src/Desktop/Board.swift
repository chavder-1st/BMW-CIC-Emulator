import AppKit
import UniformTypeIdentifiers

final class Board: NSView {
    let model: Studio
    var v: Vehicle { model.v }
    var de: Bool { model.de }
    func t(_ english: String) -> String { model.t(english) }
    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override var isOpaque: Bool { true }
    var studioMode = false
    var importing = false
    var bootTicks = 20
    var workingArea: R { studioMode ? area(0, 0, 1380, 830) : display }
    var scale: Double { min(bounds.width / workingArea.width, bounds.height / workingArea.height) }
    var origin: P { P(x: bounds.midX - scale * workingArea.midX, y: bounds.midY - scale * workingArea.midY) }
    var fans: [Screen: NSImage] = [:]
    func fitWindow() {
        let w: CGFloat = studioMode ? 1380.0 : (model.preferences.compact ? 1000 : 1280)
        let h: CGFloat = studioMode ? 830.0 : (model.preferences.compact ? 600 : 480)
        guard let window else { return }
        window.title =
            "Chavder CIC   ·   Simulation    |    " + (studioMode ? "⇥   CIC" : ("⇥   " + t("Developer panel")))
            + "    |    O   " + model.title(.options)
        window.contentMinSize = studioMode ? NSSize(width: 966, height: 581) : NSSize(width: 700, height: 262)
        if !window.styleMask.contains(.fullScreen) {
            let frame = window.screen?.visibleFrame ?? bounds
            let factor = min(1, min((frame.width - 24) / w, (frame.height - 60) / h))
            window.setContentSize(NSSize(width: w * factor, height: h * factor))
            window.center()
        }
        needsDisplay = true
    }
    @objc func switchMode() {
        showHelp = false
        studioMode.toggle()
        bootTicks = 0
        turn = nil
        dragging = nil
        fitWindow()
    }
    @objc func reboot() {
        model.go(.home)
        model.start(v.scenario)
        bootTicks = 20
        needsDisplay = true
    }
    var display: R {
        let w: Double = model.preferences.compact ? 600 : 960
        return area(504 - w / 2, 120, w, 360)
    }
    let knob = P(x: 316, y: 654)
    var hits: [(R, () -> Void)] = []
    var sliders: [(R, Sensor)] = []
    var pointer = P(x: -1, y: -1)
    var dragging: (R, Sensor)?
    var turn: Double?
    var rotation = 0.0
    var scroll = 0.0
    var page = 0
    var logOffset = 0
    var cpu: Double?
    var ram = 0.0
    var showHelp = false
    var trackArea: NSTrackingArea?
    init(_ studio: Studio) {
        model = studio
        super.init(frame: area(0, 0, 1380, 830))
        model.requestLoad = { [weak self] in self?.pickApp() }
        model.requestTools = { [weak self] in self?.switchMode() }
        model.requestRemove = { [weak self] in self?.removeApp() }
        registerForDraggedTypes([.fileURL])
    }
    required init?(coder: NSCoder) { fatalError("Programmatic view") }
    override func draw(_ dirtyRect: R) {
        box(bounds, studioMode ? deep : .black)
        NSGraphicsContext.saveGraphicsState()
        let tr = NSAffineTransform()
        tr.translateX(by: origin.x, yBy: origin.y)
        tr.scale(by: scale)
        tr.concat()
        hits.removeAll(keepingCapacity: true)
        sliders.removeAll(keepingCapacity: true)
        if studioMode {
            drawWorkspace()
        } else {
            NSBezierPath(rect: display).addClip()
            displayPanel()
        }
        if showHelp && studioMode { helpPanel() }
        NSGraphicsContext.restoreGraphicsState()
    }
    override func viewWillMove(toWindow newWindow: NSWindow?) {
        if newWindow == nil {
            hits.removeAll()
            sliders.removeAll()
        }
        super.viewWillMove(toWindow: newWindow)
    }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackArea { removeTrackingArea(trackArea) }
        let a = NSTrackingArea(
            rect: .zero,
            options: [.activeInKeyWindow, .mouseMoved, .mouseEnteredAndExited, .inVisibleRect],
            owner: self, userInfo: nil)
        addTrackingArea(a)
        trackArea = a
    }
    func point(_ e: NSEvent) -> P {
        let p = convert(e.locationInWindow, from: nil)
        return P(x: (p.x - origin.x) / scale, y: (p.y - origin.y) / scale)
    }
    override func mouseMoved(with e: NSEvent) {
        pointer = point(e)
        if hits.contains(where: { $0.0.contains(pointer) })
            || sliders.contains(where: { $0.0.contains(pointer) })
        {
            NSCursor.pointingHand.set()
        } else {
            NSCursor.arrow.set()
        }
        if studioMode { needsDisplay = true }
    }
    override func mouseExited(with e: NSEvent) {
        pointer = P(x: -1, y: -1)
        NSCursor.arrow.set()
        if studioMode { needsDisplay = true }
    }
    func run(_ command: Command) {
        if bootTicks > 0 {
            bootTicks = 0
            needsDisplay = true
            return
        }
        let compact = model.preferences.compact
        if command == .left { rotation -= .pi / 12 }
        if command == .right { rotation += .pi / 12 }
        model.command(command)
        if compact != model.preferences.compact { fitWindow() }
        if model.screen == .signals && command == .press { page = model.selection / 6 }
        needsDisplay = true
    }
    func apply(_ pair: (R, Sensor), _ p: P) {
        let (r, s) = pair
        let ratio = max(0, min(1, (p.x - r.minX) / r.width))
        let x = s.range.lowerBound + ratio * (s.range.upperBound - s.range.lowerBound)
        let factor = pow(10.0, Double(s.digits))
        v.hide(s, false)
        v.set(s, (x * factor).rounded() / factor)
    }
    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        click(point(event))
    }
    func click(_ p: P) {
        defer {
            needsDisplay = true
            model.sync()
        }
        if showHelp {
            showHelp = false
            return
        }
        let distance = hypot(p.x - knob.x, p.y - knob.y)
        if !studioMode && bootTicks > 0 {
            bootTicks = 0
            return
        }
        if studioMode && distance <= 78 {
            if distance < 43 { run(.press) } else { turn = atan2(p.y - knob.y, p.x - knob.x) }
            return
        }
        if let pair = sliders.first(where: { $0.0.contains(p) }) {
            dragging = pair
            apply(pair, p)
            return
        }
        let compact = model.preferences.compact
        hits.last(where: { $0.0.contains(p) })?.1()
        if model.preferences.compact != compact && !studioMode { fitWindow() }
    }
    override func mouseDragged(with event: NSEvent) { drag(point(event)) }
    func drag(_ p: P) {
        if let dragging { apply(dragging, p) }
        if let last = turn {
            let current = atan2(p.y - knob.y, p.x - knob.x)
            let delta = atan2(sin(current - last), cos(current - last))
            let steps = Int(delta / (.pi / 8))
            for _ in 0..<abs(steps) { run(steps > 0 ? .right : .left) }
            turn = last + Double(steps) * (.pi / 8)
        }
        needsDisplay = true
    }
    override func mouseUp(with event: NSEvent) {
        if let dragging { model.record("Override · " + dragging.1.rawValue) }
        dragging = nil
        turn = nil
    }
    override func scrollWheel(with e: NSEvent) {
        guard !showHelp, e.momentumPhase.isEmpty else { return }
        let p = point(e)
        scroll -= e.scrollingDeltaY
        let step: Double = e.hasPreciseScrollingDeltas ? 22 : 1
        guard abs(scroll) >= step else { return }
        let dir = scroll > 0 ? 1 : -1
        scroll = 0
        if studioMode && p.x > 1000 && model.panel == 2 {
            logOffset = max(0, min(model.log.count - 14, logOffset - dir))
        } else if studioMode && p.x > 1000 && model.panel == 0 {
            page = dir > 0 ? 1 : 0
        } else {
            run(dir > 0 ? .right : .left)
        }
        needsDisplay = true
    }
    override func keyDown(with e: NSEvent) {
        if showHelp {
            showHelp = false
            needsDisplay = true
            return
        }
        if e.keyCode == 48 {
            switchMode()
            return
        }
        if let key = [
            123: Command.west, 124: .east, 125: .right, 126: .left, 36: .press, 76: .press, 51: .back,
            53: .back,
        ][Int(e.keyCode)] {
            run(key)
            return
        }
        let text = e.charactersIgnoringModifiers?.lowercased() ?? ""
        if let cmd = [
            "m": Command.menu, "o": .option, "r": .radio, "n": .nav, "t": .tel, "d": .media, "p": .play,
            "+": .louder, "-": .quieter,
        ][text] {
            run(cmd)
            return
        }
        switch text {
        case " ": v.paused.toggle()
        case "l": pickApp()
        case "s": saveShot(panelOnly: e.modifierFlags.contains(.shift))
        case "h", "?":
            if !studioMode { switchMode() }
            showHelp = true
        case "b":
            v.standby.toggle()
            model.sync()
        default: super.keyDown(with: e)
        }
        needsDisplay = true
    }

    override func rightMouseDown(with event: NSEvent) { run(.option) }
    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation { .copy }
    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        guard
            let url = (sender.draggingPasteboard.readObjects(forClasses: [NSURL.self]) as? [URL])?.first
        else { return false }
        load(url)
        return true
    }
    @objc func selectScenario(_ item: NSMenuItem) {
        model.start(Scenario.allCases[item.tag])
        needsDisplay = true
    }
    func scenarios() {
        let menu = NSMenu()
        for (i, s) in Scenario.allCases.enumerated() {
            let item = menu.addItem(
                withTitle: s.name(de), action: #selector(selectScenario(_:)), keyEquivalent: "")
            item.tag = i
            item.target = self
            item.state = s == v.scenario ? .on : .off
        }
        menu.popUp(
            positioning: nil, at: P(x: origin.x + 421 * scale, y: origin.y + 56 * scale), in: self)
    }
    func capture(_ url: URL) throws {
        displayIfNeeded()
        guard let rep = bitmapImageRepForCachingDisplay(in: bounds) else {
            throw CocoaError(.fileWriteUnknown)
        }
        cacheDisplay(in: bounds, to: rep)
        guard let bytes = rep.representation(using: .png, properties: [:]) else {
            throw CocoaError(.fileWriteUnknown)
        }
        try bytes.write(to: url, options: .atomic)
    }
    func exportDisplay(_ url: URL) throws {
        let width = model.preferences.compact ? 800 : 1280
        guard
            let rep = NSBitmapImageRep(
                bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: 480, bitsPerSample: 8,
                samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                bytesPerRow: 0, bitsPerPixel: 0),
            let context = NSGraphicsContext(bitmapImageRep: rep)
        else { throw CocoaError(.fileWriteUnknown) }
        let savedHits = hits
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context.cgContext, flipped: true)
        let transform = NSAffineTransform()
        transform.translateX(by: 0, yBy: 480)
        transform.scaleX(by: 4.0 / 3, yBy: -4.0 / 3)
        transform.translateX(by: -display.minX, yBy: -display.minY)
        transform.concat()
        displayPanel()
        NSGraphicsContext.restoreGraphicsState()
        hits = savedHits
        guard let data = rep.representation(using: .png, properties: [:]) else {
            throw CocoaError(.fileWriteUnknown)
        }
        try data.write(to: url, options: .atomic)
    }
    func saveShot(panelOnly: Bool = false) {
        let picker = NSSavePanel()
        picker.allowedContentTypes = [.png]
        picker.nameFieldStringValue = "Chavder-CIC-" + v.scenario.rawValue + ".png"
        if picker.runModal() == .OK, let url = picker.url {
            do {
                if panelOnly { try exportDisplay(url) } else { try capture(url) }
                model.record("Screenshot saved")
            } catch {
                model.announce(t("Save failed"))
                model.record("Screenshot failed")
            }
        }
    }
}
