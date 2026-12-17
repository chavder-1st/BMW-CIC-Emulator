import Foundation

func testPlugins() {
    do {
        let grid = URL(fileURLWithPath: "examples/grid.json")
        let probe = URL(fileURLWithPath: "examples/probe.json")
        let plugins = Plugins()
        var logs: [String] = []
        plugins.log = { logs.append($0) }
        func values(_ input: [String: String] = [:], de: Bool = false) -> [String] {
            plugins.rows(input, de: de).map { $0.1 }
        }

        precondition(plugins.apps.isEmpty && plugins.active == nil && values().isEmpty)
        plugins.send("fault")
        try plugins.load(grid)
        try plugins.load(probe)
        precondition(plugins.apps.map { $0.id } == ["chavder.grid", "chavder.probe"])
        plugins.open("chavder.grid")
        precondition(plugins.active?.title == "Signal Grid")
        precondition(plugins.active?.title(de: true) == "Signalraster")
        let keys = ["boost", "rpm", "speed", "oil", "coolant", "transmission", "rail", "intake", "torque"]
        let signals = Dictionary(uniqueKeysWithValues: keys.map { ($0, $0) })
        plugins.send("left")
        precondition(values(signals) == keys)
        precondition(plugins.rows([:], de: true).first?.0 == "Ladedruck rel.")
        precondition(values(["rpm": "0 rpm", "speed": "  ", "oil": "—"])[0...3] == ["—", "0 rpm", "—", "—"])

        plugins.open("chavder.probe")
        precondition(values() == ["1 / 3", "Opened", "0"])
        plugins.send("press")
        plugins.send("tick")
        precondition(values(de: true) == ["1 / 3", "Druck", "1"])
        plugins.send("left")
        precondition(values(["phone": "Linked", "engine": "Idle"]) == ["Linked", "Idle", "1"])
        plugins.send("suspend")
        let logCount = logs.count
        for event in ["tick", "right", "press", "suspend", "private-unknown-event"] { plugins.send(event) }
        precondition(logs.count == logCount && values() == ["—", "—", "1"])
        plugins.send("resume")
        plugins.send("right")
        precondition(values() == ["1 / 3", "Right", "1"])
        plugins.send("right")
        precondition(values(["oil": "30 °C", "coolant": "55 °C"]) == ["30 °C", "55 °C", "—"])
        plugins.send("left")
        plugins.open("private-unknown-id")
        try plugins.load(grid)
        precondition(values() == ["1 / 3", "Left", "1"])

        let fm = FileManager.default
        let folder = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { try? fm.removeItem(at: folder) }
        let file = folder.appendingPathComponent("private-name.json")
        func reject(_ url: URL) {
            do {
                try plugins.load(url)
                preconditionFailure("Accepted an invalid app")
            } catch {
                precondition(logs.last?.hasPrefix("App rejected.") == true)
                precondition(!error.localizedDescription.contains("private-"))
            }
        }
        let cell: [String: Any] = ["source": "speed", "label": "Speed"]
        func manifest(_ changes: [String: Any]) throws {
            let base: [String: Any] = [
                "schema": "chavder.app/1", "id": "chavder.probe",
                "title": "Replacement", "pages": [[cell]],
            ]
            let data = try JSONSerialization.data(withJSONObject: base.merging(changes) { _, rhs in rhs })
            try data.write(to: file)
        }
        reject(file)
        reject(folder)
        let link = folder.appendingPathComponent("alias.json")
        try fm.createSymbolicLink(at: link, withDestinationURL: grid)
        reject(link)
        let nested = String(repeating: "[", count: 13_000) + String(repeating: "]", count: 13_000)
        for data in [
            Data(), Data("{".utf8), Data([0xff]), Data(nested.utf8), Data(repeating: 32, count: 32_769),
        ] {
            try data.write(to: file)
            reject(file)
        }
        let invalid: [[String: Any]] = [
            ["schema": "chavder.app/2"], ["id": "../private-name"], ["id": "a\n"],
            ["id": String(repeating: "a", count: 49)], ["title": " \n"], ["titleDE": NSNull()],
            ["title": "private-\u{202e}"], ["title": String(repeating: "a", count: 25)],
            ["pages": []], ["pages": [[]]], ["pages": Array(repeating: [cell], count: 9)],
            ["pages": [Array(repeating: cell, count: 10)]],
            ["pages": [[["source": "unknown", "label": "Speed"]]]],
            ["pages": [[["source": "oil", "label": "", "labelDE": "Öl"]]]],
            ["pages": [[["source": "oil", "label": "Oil", "script": "private-unused"]]]],
            ["script": "private-unused"],
        ]
        for change in invalid {
            try manifest(change)
            reject(file)
        }
        precondition(values() == ["1 / 3", "Left", "1"] && plugins.apps.count == 2)

        plugins.send("suspend")
        try plugins.load(probe)
        plugins.send("right")
        precondition(values() == ["1 / 3", "Reloaded", "0"])
        plugins.send("resume")
        precondition(values() == ["1 / 3", "Resumed", "0"])
        plugins.send("suspend")
        plugins.send("fault")
        precondition(plugins.active == nil && values().isEmpty && plugins.apps.count == 2)
        plugins.open("chavder.probe")
        try manifest([:])
        try plugins.load(file)
        precondition(plugins.active?.title(de: true) == "Replacement")
        precondition(plugins.rows([:], de: true).first?.0 == "Speed")
        precondition(values(["speed": "23 km/h"]) == ["23 km/h"])
        for i in 0..<14 {
            try manifest(["id": "sample.\(i)"])
            try plugins.load(file)
        }
        try manifest(["id": "overflow"])
        reject(file)
        try plugins.load(probe)
        precondition(plugins.apps.count == 16 && values() == ["1 / 3", "Reloaded", "0"])
        let beforeTicks = logs.count
        for _ in 0..<10_000 { plugins.send("tick") }
        precondition(logs.count == beforeTicks)
        plugins.send("left")
        precondition(values().last == "10000")
        plugins.close()
        plugins.close()
        precondition(plugins.active == nil && values().isEmpty)
        precondition(!logs.joined().contains("private-"))
    } catch {
        preconditionFailure("Unexpected plugin test error \(error.localizedDescription)")
    }
}
