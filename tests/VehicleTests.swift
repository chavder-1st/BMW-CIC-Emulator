import Foundation

func testVehicle() {
    let v = Vehicle()
    let signals = Sensor.allCases
    precondition(v.scenario == .city && v.profile == "F30")
    precondition(signals.count == 11 && Scenario.allCases.count == 15)

    // One large time step and many small ones must produce the same frame.
    for scenario in Scenario.allCases {
        let other = Vehicle()
        v.start(scenario)
        other.start(scenario)
        precondition(!scenario.name(true).isEmpty && !scenario.name(false).isEmpty)
        for _ in 0..<100 {
            v.tick(0.5)
            for _ in 0..<5 { other.tick(0.1) }
            precondition(v.elapsed == other.elapsed)
            for s in signals {
                let sample = v.value(s)
                precondition(sample == other.value(s))
                precondition((sample != nil) == (v.status(s) == "valid"))
                if let sample { precondition(s.range.contains(sample)) }
            }
        }
        v.start(scenario)
        precondition(v.elapsed == 0 && !v.paused && !v.standby)
    }

    v.start(.city)
    for s in signals {
        precondition(!s.name(true).isEmpty && !s.name(false).isEmpty && !s.unit.isEmpty)
        precondition(v.value(s) != nil)
        for value in [s.range.lowerBound, s.range.upperBound] {
            v.set(s, value)
            v.tick(1)
            precondition(v.overridden(s) && v.value(s) == value)
            v.hide(s, true)
            precondition(v.hidden(s) && v.value(s) == nil)
            v.hide(s, false)
            precondition(v.value(s) == value)
        }
        for bad in [Double.nan, .infinity, -.infinity, s.range.lowerBound - 1, s.range.upperBound + 1] {
            v.set(s, bad)
            precondition(v.status(s) == "invalid" && v.value(s) == nil)
        }
        v.set(s, nil)
        precondition(!v.overridden(s) && v.value(s) != nil)
    }

    v.set(.boost, -0.25)
    v.set(.ambient, 1)
    precondition(v.absoluteBoost == 0.75)
    v.hide(.ambient, true)
    precondition(v.absoluteBoost == nil)
    v.phone = false
    v.profile = "Basic"
    v.profile = "unknown"
    v.start(.idle)
    precondition(!v.phone && v.profile == "Basic" && !v.hidden(.ambient) && !v.overridden(.boost))
    for s in [Sensor.transmission, .rail, .intake, .torque] {
        v.set(s, 1)
        precondition(v.status(s) == "missing" && v.value(s) == nil)
    }
    v.profile = "F30"
    precondition(v.value(.torque) == 1)
    v.start(.missing)
    precondition(v.value(.oil) == nil && v.status(.oil) == "missing")
    v.hide(.oil, false)
    precondition(v.value(.oil) != nil)
    v.start(.stale)
    v.tick(5)
    precondition(v.status(.oil) == "stale" && v.age(.oil) == 8 && v.value(.oil) == nil)
    v.set(.oil, 0)
    precondition(v.age(.oil) == 0 && v.value(.oil) == 0)
    v.set(.oil, nil)
    precondition(v.status(.oil) == "stale")

    v.start(.dropout)
    v.tick(60)
    v.set(.rpm, 1000)
    precondition(signals.allSatisfy { v.status($0) == "offline" && v.value($0) == nil })
    v.connected = true
    precondition(v.value(.rpm) == 1000)
    v.start(.reconnect)
    v.tick(2.9)
    v.paused = true
    v.tick(10)
    precondition(v.elapsed == 2.9 && !v.connected)
    v.paused = false
    v.tick(0.1)
    precondition(v.connected && !v.phone && v.value(.rpm) != nil)
    v.connected = false
    v.tick(100)
    precondition(!v.connected)

    v.start(.reverse)
    precondition(v.reverse && !v.pdc)
    v.start(.pdc)
    precondition(!v.reverse && v.pdc && v.value(.speed) == 0)
    v.ignition = false
    precondition(!v.pdc && !v.engine && signals.allSatisfy { v.value($0) == nil })
    v.engine = true
    precondition(v.ignition)
    v.start(.off)
    precondition(!v.engine && v.value(.rpm) == 0 && v.value(.battery) == 12.5)
    v.start(.warm)
    precondition(v.engine && v.value(.oil)! > 70)
    let warmStart = v.value(.rpm)!
    v.tick(5)
    precondition(v.value(.rpm)! < warmStart)
    v.start(.winter)
    precondition(v.value(.rpm)! > warmStart)
    let cold = v.value(.oil)!
    v.start(.summer)
    precondition(v.value(.oil)! > cold)
    v.start(.warmup)
    let initial = v.value(.oil)!
    v.tick(120)
    let heated = v.value(.oil)!
    precondition(heated > initial && v.value(.transmission)! < heated)
    v.engine = false
    precondition(v.value(.oil) == heated)
    v.tick(60)
    let cooling = v.value(.oil)!
    precondition(cooling < heated)
    v.engine = true
    precondition(v.value(.oil) == cooling)
    v.standby = true
    v.tick(60)
    precondition(v.elapsed == 180 && v.value(.oil) == nil)
    v.standby = false
    precondition(v.value(.oil) == cooling)
    for dt in [0, -1, Double.nan, .infinity, .greatestFiniteMagnitude] { v.tick(dt) }
    precondition(v.elapsed == 180)
    v.start(.sprint)
    v.tick(5)
    precondition(v.value(.speed) == 60)
    v.start(.highway)
    precondition(v.value(.speed)! > 100)
}
