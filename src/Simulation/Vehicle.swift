import Foundation

/// Stable test-app keys. Ranges bound the editor, not a physical vehicle.
enum Sensor: String, CaseIterable, Codable {
    case speed, rpm, boost, oil, coolant, transmission, battery, rail, intake, torque, ambient

    private var metadata: (en: String, de: String, unit: String, limits: ClosedRange<Double>, digits: Int) {
        switch self {
        case .speed: return ("Speed", "Tempo", "km/h", 0...300, 0)
        case .rpm: return ("Engine speed", "Drehzahl", "rpm", 0...8000, 0)
        case .boost: return ("Boost (gauge)", "Ladedruck rel.", "bar", -0.5...3, 2)
        case .oil: return ("Engine oil", "Motoröl", "°C", -40...180, 0)
        case .coolant: return ("Coolant", "Kühlmittel", "°C", -40...150, 0)
        case .transmission: return ("Gearbox oil", "Getriebeöl", "°C", -40...180, 0)
        case .battery: return ("Voltage", "Spannung", "V", 8...16, 1)
        case .rail: return ("Rail pressure", "Raildruck", "bar", 0...2500, 0)
        case .intake: return ("Intake air", "Ansaugluft", "°C", -40...140, 0)
        case .torque: return ("Torque", "Drehmoment", "Nm", -150...800, 0)
        case .ambient: return ("Atmosphere", "Luftdruck", "bar", 0.6...1.1, 2)
        }
    }

    var unit: String { metadata.unit }
    var range: ClosedRange<Double> { metadata.limits }
    var digits: Int { metadata.digits }
    func name(_ de: Bool) -> String { de ? metadata.de : metadata.en }
}

enum Scenario: String, CaseIterable, Codable {
    case winter, summer, warmup, city, highway, sprint, idle, off
    case missing, stale, dropout, reconnect, reverse, pdc, warm

    func name(_ de: Bool) -> String {
        switch self {
        case .winter: return de ? "Kaltstart · Winter" : "Cold start · winter"
        case .summer: return de ? "Kaltstart · Sommer" : "Cold start · summer"
        case .warmup: return de ? "Warmlauf" : "Warming up"
        case .city: return de ? "Stadtverkehr" : "City traffic"
        case .highway: return de ? "Autobahn" : "Highway"
        case .sprint: return de ? "Beschleunigung" : "Acceleration"
        case .idle: return de ? "Leerlauf" : "Idle"
        case .off: return de ? "Motor aus" : "Engine off"
        case .missing: return de ? "Sensor fehlt" : "Missing sensor"
        case .stale: return de ? "Daten veraltet" : "Stale data"
        case .dropout: return de ? "Datenabbruch" : "Data loss"
        case .reconnect: return de ? "Wiederverbindung" : "Reconnect"
        case .reverse: return de ? "Rückfahrkamera" : "Rear camera"
        case .pdc: return de ? "Parkhilfe" : "Parking sensors"
        case .warm: return de ? "Warmstart" : "Warm start"
        }
    }
}

/// A deterministic, offline source. The UI thread owns both updates and reads.
final class Vehicle {
    private(set) var scenario: Scenario = .city
    private(set) var elapsed: Double = 0
    var paused = false
    var standby = false
    var phone = true
    var connected = true
    var reverse = false
    var pdc = false
    var ignition = true {
        didSet {
            if !ignition {
                engine = false
                reverse = false
                pdc = false
            }
        }
    }
    var engine = true {
        willSet {
            guard newValue != engine else { return }
            // Continue from the current fluid temperatures when the engine changes state.
            thermalBase = [
                .oil: generated(.oil), .coolant: generated(.coolant),
                .transmission: generated(.transmission),
            ]
            thermalStart = elapsed
        }
        didSet { if engine { ignition = true } }
    }
    var profile = "F30" {
        didSet { if profile != "F30" && profile != "Basic" { profile = oldValue } }
    }

    private var thermalBase: [Sensor: Double] = [:]
    private var thermalStart: Double = 0
    private var overrides: [Sensor: Double] = [:]
    private var disabled: Set<Sensor> = []
    private static let optionalSignals: Set<Sensor> = [.transmission, .rail, .intake, .torque]

    func start(_ scenario: Scenario) {
        ignition = true
        engine = scenario != .off
        self.scenario = scenario
        elapsed = 0
        thermalBase.removeAll(keepingCapacity: true)
        thermalStart = 0
        paused = false
        standby = false
        connected = scenario != .dropout && scenario != .reconnect
        reverse = scenario == .reverse
        pdc = scenario == .pdc
        overrides.removeAll(keepingCapacity: true)
        disabled.removeAll(keepingCapacity: true)
        if scenario == .missing { disabled.insert(.oil) }
    }

    func tick(_ dt: Double) {
        guard !paused, !standby, dt.isFinite, dt > 0 else { return }
        // Keep decimal timer steps reproducible at event boundaries.
        let next = ((elapsed + dt) * 1_000_000).rounded() / 1_000_000
        guard next.isFinite, next < Double(Int.max) else { return }
        if scenario == .reconnect && elapsed < 3 && next >= 3 { connected = true }
        elapsed = next
    }

    func set(_ s: Sensor, _ value: Double?) { overrides[s] = value }
    func overridden(_ s: Sensor) -> Bool { overrides[s] != nil }
    func hidden(_ s: Sensor) -> Bool { disabled.contains(s) }
    func hide(_ s: Sensor, _ flag: Bool) {
        if flag { disabled.insert(s) } else { disabled.remove(s) }
    }

    /// The stale fixture starts with an oil sample already three virtual seconds old.
    func age(_ s: Sensor) -> Double? {
        guard ignition, !standby, connected, !hidden(s),
            !(profile == "Basic" && Self.optionalSignals.contains(s))
        else { return nil }
        return scenario == .stale && s == .oil && !overridden(s) ? 3 + elapsed : 0
    }

    func status(_ s: Sensor) -> String {
        if standby || !ignition || !connected { return "offline" }
        guard let age = age(s) else { return "missing" }
        if age > 2 { return "stale" }
        if let value = overrides[s], !value.isFinite || !s.range.contains(value) { return "invalid" }
        return "valid"
    }

    func value(_ s: Sensor) -> Double? {
        guard status(s) == "valid" else { return nil }
        return overrides[s] ?? generated(s)
    }

    /// Gauge pressure and atmospheric pressure are independent simulator inputs in bar.
    var absoluteBoost: Double? {
        guard let gauge = value(.boost), let atmospheric = value(.ambient) else { return nil }
        return gauge + atmospheric
    }

    private var airTemperature: Double {
        switch scenario {
        case .winter: return -8
        case .summer: return 28
        default: return 22
        }
    }

    private func generated(_ s: Sensor) -> Double {
        switch s {
        case .oil: return temperature(s, target: 96, timeConstant: 92)
        case .coolant: return temperature(s, target: 89, timeConstant: 52)
        case .transmission: return temperature(s, target: 81, timeConstant: 134)
        case .battery: return engine ? 14.1 + 0.15 * sin(elapsed / 6) : 12.5
        case .ambient: return 1.01
        case .intake: return airTemperature + 18 * motion.load
        case .speed: return motion.speed
        case .rpm: return motion.rpm
        case .boost: return 1.8 * motion.load
        case .rail: return engine ? 310 + 1400 * motion.load : 0
        case .torque: return engine ? 38 + 480 * motion.load : 0
        }
    }

    private func temperature(_ s: Sensor, target: Double, timeConstant: Double) -> Double {
        let initial: Double
        switch scenario {
        case .winter, .summer: initial = airTemperature
        case .warmup: initial = 39
        default: initial = target - 6
        }
        let start = thermalBase[s] ?? initial
        let destination = engine ? target : airTemperature
        let duration = engine ? timeConstant : 600
        return destination + (start - destination) * exp(-(elapsed - thermalStart) / duration)
    }

    // Synthetic waveforms for UI testing. No random values or dependence on wall time.
    private var motion: (speed: Double, rpm: Double, load: Double) {
        guard engine else { return (0, 0, 0) }
        let t = elapsed
        let idle = 760 + 16 * sin(t * 2)
        if reverse { return (3, 920, 0.06) }
        if pdc { return (0, idle, 0) }
        switch scenario {
        case .idle, .off, .reverse, .pdc:
            return (0, idle, 0)
        case .warm:
            return (0, idle + 210 * exp(-t / 2), 0)
        case .winter, .summer:
            return (0, idle + 440 * exp(-t / 12), 0)
        case .highway:
            let wave = sin(t / 7)
            return (126 + 12 * wave, 2150 + 175 * wave, 0.36 + 0.14 * cos(t / 7))
        case .sprint:
            let stage = t.truncatingRemainder(dividingBy: 22)
            let progress = stage < 10 ? stage / 10 : (22 - stage) / 12
            let load = stage < 10 ? min(1, progress * 4) : 0
            return (120 * progress, idle + 2700 * progress + 680 * load, load)
        default:
            let cycle = t / 4
            let pace = max(0, 0.4 + 0.6 * sin(cycle))
            let load = pace == 0 ? 0 : pace * (0.48 + 0.29 * cos(cycle))
            return (54 * pace, idle + 1350 * pace + 700 * load, load)
        }
    }
}
