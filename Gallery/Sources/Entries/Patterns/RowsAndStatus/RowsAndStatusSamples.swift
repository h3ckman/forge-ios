// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

// Sample data that moves, for the rows-and-status patterns: a print that heats, prints, pauses
// and finishes, and the formatting its values go through.

/// A print that moves, for the status hero, the live rows and the live values. `tick()` moves it
/// one step (a second on the stage); its values roll in place as they change.
struct PrintSimulation: Equatable {
    var state: PrinterStateBadge.State
    var progress: Double
    var nozzle: Double
    var nozzleTarget: Double
    var bed: Double
    var bedTarget: Double
    /// 0 to 1.
    var fan: Double
    /// mm/s.
    var speed: Double
    var secondsLeft: Int
    var layers = 200
    var ticks = 0
    /// The nozzle's last half minute, oldest first.
    var nozzleHistory: [Double] = []

    var layer: Int { max(1, Int((progress * Double(layers)).rounded(.up))) }

    /// How near the nozzle is to its target, 0 to 1.
    var heatFraction: Double { nozzleTarget > 0 ? min(nozzle / nozzleTarget, 1) : 0 }

    /// Both heaters at their targets.
    var isWarm: Bool { abs(nozzle - nozzleTarget) < 1.5 && abs(bed - bedTarget) < 1 }

    /// The sample at the moment it arrives in `state`.
    static func sample(_ state: PrinterStateBadge.State) -> PrintSimulation {
        var print: PrintSimulation
        switch state {
        case .heating:
            print = PrintSimulation(state: state, progress: 0, nozzle: 148, nozzleTarget: 215, bed: 47, bedTarget: 60, fan: 0,
                                    speed: 0, secondsLeft: 4_620)
        case .printing:
            print = PrintSimulation(state: state, progress: 0.42, nozzle: 215, nozzleTarget: 215, bed: 60, bedTarget: 60, fan: 0.8,
                                    speed: 180, secondsLeft: 4_320)
        case .paused:
            print = PrintSimulation(state: state, progress: 0.77, nozzle: 215, nozzleTarget: 215, bed: 60, bedTarget: 60, fan: 0,
                                    speed: 0, secondsLeft: 1_080)
        case .done:
            print = PrintSimulation(state: state, progress: 1, nozzle: 96, nozzleTarget: 0, bed: 52, bedTarget: 0, fan: 1,
                                    speed: 0, secondsLeft: 0)
        case .error:
            print = PrintSimulation(state: state, progress: 0.31, nozzle: 0, nozzleTarget: 0, bed: 0, bedTarget: 0, fan: 0,
                                    speed: 0, secondsLeft: 0)
        case .idle:
            print = PrintSimulation(state: state, progress: 0, nozzle: 24, nozzleTarget: 0, bed: 23, bedTarget: 0, fan: 0,
                                    speed: 0, secondsLeft: 0)
        case .offline:
            print = PrintSimulation(state: state, progress: 0, nozzle: 0, nozzleTarget: 0, bed: 0, bedTarget: 0, fan: 0,
                                    speed: 0, secondsLeft: 0)
        }
        print.nozzleHistory = Samples.nozzleHistory.suffix(24).map { $0.celsius * (print.nozzle > 0 ? print.nozzle / 215 : 0) }
        return print
    }

    /// One step: heaters approach their targets, the print advances, a finished printer cools.
    /// An error or a lost connection freezes everything.
    mutating func tick() {
        ticks += 1
        let jitter = sin(Double(ticks) * 1.3) * 0.6
        switch state {
        case .heating:
            nozzle = Self.approach(nozzle, nozzleTarget, by: 0.22)
            bed = Self.approach(bed, bedTarget, by: 0.25)
            secondsLeft = max(0, secondsLeft - 1)
        case .printing:
            progress = min(1, progress + 0.004)
            secondsLeft = max(0, secondsLeft - 41)
            nozzle = nozzleTarget + jitter
            bed = bedTarget + jitter / 3
            speed = 180 + (sin(Double(ticks) * 0.7) * 25).rounded()
            fan = 0.8 + sin(Double(ticks) * 0.4) * 0.1
        case .paused:
            nozzle = nozzleTarget + jitter / 2
            bed = bedTarget
        case .done:
            nozzle = Self.approach(nozzle, 24, by: 0.08)
            bed = Self.approach(bed, 23, by: 0.06)
            fan = Self.approach(fan, 0, by: 0.2)
        case .idle:
            nozzle = 24 + jitter / 2
            bed = 23 + jitter / 4
        case .error, .offline:
            return
        }
        nozzleHistory.append(nozzle)
        if nozzleHistory.count > 24 { nozzleHistory.removeFirst(nozzleHistory.count - 24) }
    }

    /// Moves `value` a fraction of the way to `target`, landing on it when close.
    private static func approach(_ value: Double, _ target: Double, by fraction: Double) -> Double {
        let next = value + (target - value) * fraction
        return abs(target - next) < 0.6 ? target : next
    }
}

/// How the rows-and-status entries format their sample values, in Tune's units and region.
enum RowsAndStatusFormat {
    /// A temperature given in °C: its number in the chosen unit, that number's digits, and the
    /// unit's symbol, so the digits and the unit can be set apart.
    static func degrees(_ celsius: Double, _ context: EntryContext) -> (number: Double, digits: String, unit: String) {
        let unit = context.conditions.temperature.unit
        let number = Measurement(value: celsius, unit: UnitTemperature.celsius).converted(to: unit).value
        return (number, context.number(number), unit == .celsius ? "°C" : "°F")
    }

    /// "1 hr, 12 min", or seconds under a minute, in the chosen region.
    static func duration(seconds: Int, _ context: EntryContext) -> String {
        let duration = Duration.seconds(seconds)
        let units: Set<Duration.UnitsFormatStyle.Unit> = seconds < 60 ? [.seconds] : [.hours, .minutes]
        return duration.formatted(.units(allowed: units, width: .abbreviated).locale(context.conditions.locale))
    }

    /// A fraction as a whole percentage in the chosen region: "42%".
    static func percent(_ fraction: Double, _ context: EntryContext) -> String {
        fraction.formatted(.percent.precision(.fractionLength(0)).locale(context.conditions.locale))
    }
}

/// A sample model's picture: its symbol on its color, ours (rule 29).
struct RowsAndStatusArt: View {
    let systemImage: String
    let color: Color
    var font: Font = .title2

    var body: some View {
        ZStack {
            Rectangle().fill(color.gradient)
            Image(systemName: systemImage)
                .font(font.weight(.semibold))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.2), radius: Tokens.Spacing.xxs, y: 1)
        }
    }
}

extension View {
    /// Runs `step` every second of sample time while the entry is live on the stage: never on
    /// cards or in snapshots, and slower or faster with the Gallery's motion speed.
    func rowsAndStatusTicker(_ isLive: Bool, id: some Equatable, step: @escaping @MainActor () -> Void) -> some View {
        modifier(RowsAndStatusTicker(isLive: isLive, step: step, id: AnyHashable(String(describing: id))))
    }
}

private struct RowsAndStatusTicker: ViewModifier {
    let isLive: Bool
    let step: @MainActor () -> Void
    let id: AnyHashable
    @Environment(\.isGalleryThumbnail) private var isThumbnail
    @Environment(\.isGallerySnapshot) private var isSnapshot
    @Environment(\.forgeMotion) private var motion

    func body(content: Content) -> some View {
        content.task(id: TaskKey(id: id, live: isLive && !isThumbnail && !isSnapshot, speed: motion.speed)) {
            guard isLive, !isThumbnail, !isSnapshot else { return }
            let seconds = min(max(motion.speed > 0 ? 1 / motion.speed : 1, 0.25), 5)
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(seconds))
                if Task.isCancelled { break }
                step()
            }
        }
    }

    private struct TaskKey: Hashable {
        let id: AnyHashable
        let live: Bool
        let speed: Double
    }
}
