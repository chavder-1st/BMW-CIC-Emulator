import AppKit

func memoryMiB() -> Double {
    var info = mach_task_basic_info()
    var count = mach_msg_type_number_t(
        MemoryLayout.size(ofValue: info) / MemoryLayout<integer_t>.size)
    let result = withUnsafeMutablePointer(to: &info) {
        $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
            task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), $0, &count)
        }
    }
    return result == KERN_SUCCESS ? Double(info.resident_size) / 1_048_576 : 0
}

final class Host: NSObject, NSApplicationDelegate {
    var window: NSWindow!
    var board: Board!
    var timer: Timer?
    var previousCPU = clock()
    var previousTime = ProcessInfo.processInfo.systemUptime
    let args = CommandLine.arguments

    func applicationDidFinishLaunching(_ notification: Notification) {
        let review = args.contains("--review")
        let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Chavder CIC")
        let model = Studio(
            directory: review ? nil : folder)
        model.panel = review ? 0 : 1
        board = Board(model)
        board.studioMode = review
        window = NSWindow(
            contentRect: board.bounds, styleMask: [.titled, .resizable, .miniaturizable, .closable],
            backing: .buffered, defer: false)
        window.title = "Chavder  ·  CIC Studio"
        window.appearance = NSAppearance(named: .darkAqua)
        window.isReleasedWhenClosed = false
        window.contentView = board
        window.contentMinSize = NSSize(width: 966, height: 581)
        window.collectionBehavior = .fullScreenPrimary
        if !review { board.fitWindow() }
        let menu = NSMenu()
        let main = NSMenuItem()
        menu.addItem(main)
        let appMenu = NSMenu()
        main.submenu = appMenu
        appMenu.addItem(withTitle: "Chavder CIC · Help", action: #selector(help), keyEquivalent: "?")
        appMenu.addItem(
            withTitle: "Quit Chavder CIC", action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q")
        let view = NSMenuItem()
        menu.addItem(view)
        let viewMenu = NSMenu(title: "View")
        view.submenu = viewMenu
        viewMenu.addItem(
            withTitle: "Toggle Full Screen", action: #selector(NSWindow.toggleFullScreen(_:)),
            keyEquivalent: "f"
        ).keyEquivalentModifierMask = [.control, .command]
        viewMenu.addItem(
            withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        let actions = NSMenuItem()
        menu.addItem(actions)
        let tools = NSMenu(title: "Simulation")
        actions.submenu = tools
        for (text, selector, key) in [
            ("CIC  /  " + model.t("Developer panel"), #selector(Board.switchMode), "1"),
            (model.title(.options), #selector(options), "o"),
            (model.t("Add extension"), #selector(Board.pickApp), "l"),
            (model.t("Remove extension …"), #selector(Board.removeApp), ""),
            ("Screenshot", #selector(saveDisplay), "s"),
            (model.de ? "Neustart" : "Restart", #selector(Board.reboot), "r"),
        ] { tools.addItem(withTitle: text, action: selector, keyEquivalent: key) }
        let edit = NSMenuItem()
        menu.addItem(edit)
        let editing = NSMenu(title: "Edit")
        edit.submenu = editing
        for (text, key, selector) in [
            ("Copy", "c", "copy:"), ("Paste", "v", "paste:"), ("Cut", "x", "cut:"),
            ("Select All", "a", "selectAll:"),
        ] {
            editing.addItem(withTitle: text, action: NSSelectorFromString(selector), keyEquivalent: key)
        }
        NSApp.mainMenu = menu
        window.center()
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(board)
        if review {
            DispatchQueue.main.async { self.review() }
            return
        }
        NSApp.activate(ignoringOtherApps: true)
        if let index = args.firstIndex(of: "--app"), index + 1 < args.count {
            board.bootTicks = 0
            do { try model.load(URL(fileURLWithPath: args[index + 1])) } catch { board.problem(error) }
        }
        if let index = args.firstIndex(of: "--scenario"), index + 1 < args.count,
            let scenario = Scenario(rawValue: args[index + 1])
        {
            model.start(scenario)
        }
        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            guard let self else { return }
            if self.board.bootTicks > 0 {
                self.board.bootTicks -= 1
                self.board.needsDisplay = true
                return
            }
            let previousNotice = model.noticeTime
            let previousMinute = Int(model.v.elapsed) / 60
            model.tick()
            let refresh = self.sample()
            let dynamic =
                self.board.studioMode || model.plugins.active != nil || model.overlay
                || model.screen == .signals
            if (dynamic && (refresh || !model.v.paused)) || previousNotice > 0
                || Int(model.v.elapsed) / 60 != previousMinute
            {
                self.board.needsDisplay = true
            }
        }
    }
    @objc func options() { board.run(.option) }
    @objc func saveDisplay() { board.saveShot(panelOnly: true) }
    @objc func help() {
        if !board.studioMode { board.switchMode() }
        board.showHelp = true
        board.needsDisplay = true
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
    @discardableResult func sample() -> Bool {
        let time = ProcessInfo.processInfo.systemUptime
        let now = clock()
        guard time - previousTime >= 1 else { return false }
        board.cpu = 100 * Double(now - previousCPU) / Double(CLOCKS_PER_SEC) / (time - previousTime)
        board.ram = memoryMiB()
        previousCPU = now
        previousTime = time
        return true
    }

    // Exercise the same native window, hit regions, model and PNG path used by the desktop app.
    private func review() {
        let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent("build/review")
        let m = board.model
        func draw() {
            board.needsDisplay = true
            board.displayIfNeeded()
        }
        func shot(_ name: String) throws {
            try autoreleasepool {
                sample()
                draw()
                try board.capture(root.appendingPathComponent(name + ".png"))
            }
        }
        do {
            try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
            func displayShot(_ name: String) throws {
                try board.exportDisplay(root.appendingPathComponent(name + ".png"))
            }
            precondition(m.title(.home) == "Hauptmenü" && m.plugins.apps.isEmpty)
            try displayShot("startup")
            board.bootTicks = 0
            board.ram = memoryMiB()
            try shot("studio")
            try displayShot("wide-screen")
            board.run(.press)
            precondition(m.screen == .navigation)
            board.run(.press)
            precondition(m.screen == .version)
            try displayShot("version")
            board.run(.menu)
            board.run(.media)
            try displayShot("media")
            board.run(.east)
            precondition(m.screen == .external)
            try displayShot("external")
            board.run(.west)
            m.go(.connected)
            try displayShot("connected")
            board.run(.option)
            try displayShot("options")
            board.run(.menu)
            m.preferences.german = false
            m.go(.navigation)
            m.go(.home)
            try shot("studio-en")
            try displayShot("home-en")
            m.preferences.german = true
            board.click(P(x: 316, y: 654))
            precondition(m.screen == .navigation)
            draw()
            board.click(P(x: 100, y: 586))
            precondition(m.screen == .home)
            board.click(P(x: 316, y: 591))
            board.drag(P(x: 345, y: 598))
            precondition(m.selection == 4)
            board.turn = nil
            try m.load(URL(fileURLWithPath: "examples/grid.json"))
            try m.load(URL(fileURLWithPath: "examples/probe.json"))
            board.click(P(x: 1156, y: 241))
            precondition(m.v.overridden(.speed))
            board.dragging = nil
            board.click(P(x: 1316, y: 242))
            precondition(!m.v.overridden(.speed))
            board.click(P(x: 1180, y: 171))
            draw()
            board.click(P(x: 1110, y: 335))
            precondition(m.plugins.active?.id == "chavder.grid")
            try shot("grid")
            m.preferences.german = false
            try shot("grid-en")
            m.preferences.german = true
            board.click(P(x: 1110, y: 389))
            precondition(m.plugins.active?.id == "chavder.probe")
            m.command(.right)
            m.preferences.compact = true
            m.preferences.night = true
            m.preferences.german = false
            try shot("compact")
            try board.exportDisplay(root.appendingPathComponent("compact-screen.png"))
            m.start(.reverse)
            try shot("parking")
            board.run(.back)
            precondition(!m.overlay && m.plugins.active != nil)
            board.click(P(x: 1240, y: 677))
            precondition(m.plugins.active == nil && m.screen == .home)
            m.preferences.compact = false
            m.panel = 0
            m.start(.highway)
            try shot("night")
            m.preferences.german = true
            m.start(.stale)
            m.openApp("chavder.grid")
            try shot("stale")
            m.panel = 2
            try shot("log")
            m.panel = 0
            board.showHelp = true
            try shot("help")
            board.showHelp = false
            m.plugins.close()
            for compact in [true, false] {
                m.preferences.compact = compact
                for page in Screen.allCases {
                    m.go(page)
                    let initial = m.selection
                    for _ in m.items {
                        autoreleasepool { draw() }
                        board.run(.right)
                    }
                    precondition(m.selection == initial)
                }
            }
            m.start(.city)
            m.go(.home)
            let startMemory = memoryMiB()
            let startTime = ProcessInfo.processInfo.systemUptime
            var times = [Double]()
            for i in 0..<300 {
                autoreleasepool {
                    if i % 100 == 0 { m.go(.home) }
                    if i % 100 == 50 { m.openApp("chavder.grid") }
                    let stamp = ProcessInfo.processInfo.systemUptime
                    m.tick()
                    draw()
                    times.append(1000 * (ProcessInfo.processInfo.systemUptime - stamp))
                }
            }
            times.sort()
            print(
                String(
                    format: "300 native updates | %.3f s | p50 %.2f ms | p95 %.2f ms | RSS %.2f -> %.2f MiB",
                    ProcessInfo.processInfo.systemUptime - startTime, times[149], times[284], startMemory,
                    memoryMiB()))
            print("PASS · native control and screenshot checks")
            NSApp.terminate(nil)
        } catch {
            print(error)
            exit(1)
        }
    }
}

let app = NSApplication.shared
let host = Host()
app.setActivationPolicy(.regular)
app.delegate = host
app.run()
