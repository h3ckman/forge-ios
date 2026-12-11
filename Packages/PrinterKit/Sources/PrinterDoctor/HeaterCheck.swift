// SPDX-License-Identifier: MPL-2.0
import Foundation
import PrinterKit

/// Heater checks over Klipper's `Stats` lines: sudden jumps in a reading while the target
/// holds (a heater can't gain or lose 10 °C in a second; a loose thermistor wire can show
/// it), and swings around the target (PID tuning).
public struct HeaterCheck: Sendable {
    /// A reading that moves at least this many °C between two `Stats` lines is a glitch.
    public var jump: Double = 10
    /// …at no less than this rate, °C per second.
    public var rate: Double = 5
    /// A glitch starts near the target: within this many °C of it.
    public var nearTarget: Double = 15
    /// The target must have held this long, seconds.
    public var settle: Double = 30
    /// A jump the other way within this many seconds is the reading coming back, not a new glitch.
    public var recovery: Double = 10
    /// Swings count when the reading leaves the target by more than this, °C.
    public var swingBand: Double = 3

    public init() {}

    struct Sample {
        var line: Int
        var time: Double
        var target: Double
        var temp: Double
        var power: Double?
    }

    /// Every heater's glitches, in log order.
    public func glitches(in log: KlipperLog) -> [HeaterGlitch] {
        var found: [HeaterGlitch] = []
        for (heater, samples) in Self.samples(in: log) {
            found += glitches(heater: heater, samples: samples, log: log)
        }
        return found.sorted { $0.line < $1.line }
    }

    func glitches(heater: String, samples: [Sample], log: KlipperLog) -> [HeaterGlitch] {
        var result: [HeaterGlitch] = []
        var targetSince = samples.first?.time ?? 0
        var lastEvent: (time: Double, drop: Bool)?
        let role = Self.role(heater)
        for (previous, current) in zip(samples, samples.dropFirst()) {
            if current.target != previous.target || current.target <= 0 || current.time < previous.time {
                targetSince = current.time
                continue
            }
            let interval = current.time - previous.time
            guard interval > 0, interval <= 3 else { continue }
            let since = targetSince
            let change = current.temp - previous.temp
            guard abs(change) >= jump, abs(change) / interval >= rate else { continue }
            let drop = change < 0
            if let last = lastEvent, last.drop != drop, current.time - last.time <= recovery {
                lastEvent = nil   // the reading coming back
                continue
            }
            guard previous.time - since >= settle, abs(previous.temp - previous.target) <= nearTarget else { continue }
            lastEvent = (current.time, drop)
            result.append(HeaterGlitch(
                heater: heater, role: role, file: log.document.name, line: current.line,
                time: log.unixTime(monotonic: current.time, at: current.line).map(Date.init(timeIntervalSince1970:)),
                target: current.target, from: previous.temp, to: current.temp, interval: interval, power: current.power
            ))
        }
        return result
    }

    /// Glitches grouped by heater, with counts and the worst cases.
    public static func summarize(_ glitches: [HeaterGlitch]) -> [HeaterGlitches] {
        Dictionary(grouping: glitches, by: \.heater).compactMap { heater, list in
            guard let first = list.first, let last = list.last else { return nil }
            let drops = list.filter(\.isDrop)
            let landings = drops.map(\.to).sorted()
            return HeaterGlitches(
                heater: heater, role: first.role, drops: drops.count, spikes: list.count - drops.count,
                worst: Array(list.sorted { abs($0.change) > abs($1.change) }.prefix(5)),
                typicalLanding: landings.isEmpty ? nil : landings[landings.count / 2],
                dropsAtFullPower: drops.filter { ($0.power ?? 0) >= 0.99 }.count,
                first: first, last: last
            )
        }
        .sorted { $0.heater < $1.heater }
    }

    /// The stretch with the most swings for each heater, when it swings enough to matter
    /// (at least `minimumCycles`, at least `minimumPerHour`).
    public func oscillations(in log: KlipperLog, glitches: [HeaterGlitch], minimumCycles: Int = 5, minimumPerHour: Double = 6) -> [HeaterOscillation] {
        let glitchLines = Dictionary(grouping: glitches, by: \.heater).mapValues { Set($0.map(\.line)) }
        var result: [HeaterOscillation] = []
        for (heater, samples) in Self.samples(in: log) {
            let skip = glitchLines[heater] ?? []
            var best: HeaterOscillation?
            var stretch: [Sample] = []
            func close() {
                defer { stretch = [] }
                guard let o = oscillation(heater: heater, stretch: stretch, log: log), o.cycles >= minimumCycles,
                      Double(o.cycles) / max(o.minutes / 60, 1.0 / 60) >= minimumPerHour else { return }
                if o.cycles > (best?.cycles ?? 0) { best = o }
            }
            var skipUntil = -Double.infinity
            for sample in samples {
                if let last = stretch.last, sample.target != last.target || sample.time - last.time > 5 { close() }
                if skip.contains(sample.line) { skipUntil = sample.time + recovery }
                guard sample.target > 0, sample.time > skipUntil else { continue }
                stretch.append(sample)
            }
            close()
            if let best { result.append(best) }
        }
        return result.sorted { $0.heater < $1.heater }
    }

    private func oscillation(heater: String, stretch: [Sample], log: KlipperLog) -> HeaterOscillation? {
        // Start once the reading first reaches the target, so the warm-up isn't a swing.
        guard let start = stretch.firstIndex(where: { abs($0.temp - $0.target) < 1 }) else { return nil }
        let settled = stretch[start...]
        guard let first = settled.first, let last = settled.last, last.time - first.time >= 300 else { return nil }
        var side = 0, halfSwings = 0, amplitude = 0.0
        for s in settled {
            let deviation = s.temp - s.target
            amplitude = max(amplitude, abs(deviation))
            let now = deviation > swingBand ? 1 : deviation < -swingBand ? -1 : 0
            if now != 0, now != side {
                if side != 0 { halfSwings += 1 }
                side = now
            }
        }
        return HeaterOscillation(
            heater: heater, role: Self.role(heater), target: first.target, cycles: halfSwings / 2, amplitude: amplitude,
            minutes: (last.time - first.time) / 60, file: log.document.name, lines: first.line...last.line
        )
    }

    /// Samples per heater: every `Stats` section with both `target` and `temp`.
    static func samples(in log: KlipperLog) -> [String: [Sample]] {
        var result: [String: [Sample]] = [:]
        for stats in log.stats {
            for (name, values) in stats.sections {
                guard let target = values["target"], let temp = values["temp"] else { continue }
                result[name, default: []].append(Sample(line: stats.line, time: stats.time, target: target, temp: temp, power: values["pwm"]))
            }
        }
        return result
    }

    /// Klipper's heater names in `Stats` lines, as roles.
    public static func role(_ name: String) -> HeaterRole {
        if name == "heater_bed" { return .bed }
        if name.hasPrefix("extruder") {
            let suffix = name.dropFirst("extruder".count)
            if suffix.isEmpty { return .nozzle(0) }
            if let n = Int(suffix) { return .nozzle(n) }
        }
        return name.lowercased().contains("chamber") ? .chamber : .other(name)
    }
}
