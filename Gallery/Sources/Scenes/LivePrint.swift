// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// A print that runs while a scene is open: progress ticks, temperatures drift around their
/// targets, layers climb, and after about a minute it finishes. Scenes share it so the dashboard,
/// the accessory and the camera tell the same story. Time follows Tune's motion speed and stands
/// still in snapshots (the values then hold at their start). Under Reduce Motion it keeps
/// running: the values change without movement.
struct LivePrint: Sendable, Equatable {
    /// Seconds of printing since the scene opened, at the motion speed; it stands still while
    /// the print is paused or stopped.
    var elapsed: Double
    /// Seconds since the scene opened, at the motion speed, paused or not: the clock a
    /// `LivePrintSession` measures pauses against.
    var clock: Double = 0
    var isPaused = false
    /// Seconds since the print was stopped, or nil while it hasn't been.
    var stoppedFor: Double?

    /// How long the sample print takes to finish once the scene opens.
    static let secondsToFinish = 60.0
    static let startProgress = 0.42
    static let totalLayers = 214
    static let nozzleTarget = 215.0
    static let bedTarget = 60.0

    var isStopped: Bool { stoppedFor != nil }
    var isDone: Bool { !isStopped && elapsed >= Self.secondsToFinish }

    /// 0…1.
    var progress: Double {
        min(1, Self.startProgress + (1 - Self.startProgress) * elapsed / Self.secondsToFinish)
    }

    var layer: Int { max(1, Int((progress * Double(Self.totalLayers)).rounded(.down))) }

    /// Minutes left, counting down from 1 h 12 min to none.
    var minutesLeft: Int {
        isDone || isStopped ? 0 : max(1, Int((72 * (1 - progress) / (1 - Self.startProgress)).rounded()))
    }

    /// Seconds the heaters have been cooling: since the print finished or was stopped.
    private var coolingFor: Double? {
        if let stoppedFor { return stoppedFor }
        return isDone ? elapsed - Self.secondsToFinish : nil
    }

    /// The nozzle wanders a degree or two around its target, and cools once the print is done.
    var nozzle: Double {
        if let coolingFor { return max(40, Self.nozzleTarget - coolingFor * 3) }
        return Self.nozzleTarget + 1.4 * sin(elapsed * 0.9) + 0.6 * sin(elapsed * 2.3)
    }

    var bed: Double {
        if let coolingFor { return max(30, Self.bedTarget - coolingFor * 0.6) }
        return Self.bedTarget + 0.5 * sin(elapsed * 0.4)
    }

    /// The part-cooling fan, 0…1.
    var fan: Double { isDone || isStopped ? 0 : 0.8 + 0.05 * sin(elapsed * 0.7) }

    /// The heaters' targets: off once the print is done or stopped.
    var nozzleTargetNow: Double? { isDone || isStopped ? nil : Self.nozzleTarget }
    var bedTargetNow: Double? { isDone || isStopped ? nil : Self.bedTarget }

    /// The last `count` nozzle readings, a second apart, oldest first: a chart's series.
    func nozzleHistory(count: Int = 60) -> [(second: Int, celsius: Double)] {
        (0..<count).map { index in
            let t = elapsed - Double(count - 1 - index)
            return (index, LivePrint(elapsed: max(0, t)).nozzle)
        }
    }

    /// The last `count` readings of a heater, a second apart, oldest first, including the drift
    /// before the scene opened, the hold while paused and the cooling after a stop.
    func readings(count: Int = 60, of heater: KeyPath<LivePrint, Double>) -> [Double] {
        (0..<count).map { index in
            self.earlier(by: Double(count - 1 - index))[keyPath: heater]
        }
    }

    /// The print as it was `seconds` ago.
    private func earlier(by seconds: Double) -> LivePrint {
        var past = self
        past.clock -= seconds
        if let stoppedFor {
            if stoppedFor >= seconds {
                past.stoppedFor = stoppedFor - seconds
            } else {
                past.stoppedFor = nil
                past.elapsed = elapsed - (seconds - stoppedFor)
            }
        } else if !isPaused {
            past.elapsed = elapsed - seconds
        }
        return past
    }
}

/// The controls a scene puts on its `LivePrint`: pause, resume, stop and start over. Hold one
/// in the scene's state and run every view of the print from it (`livePrint(_:content:)`), so
/// the dashboard and the tab bar's accessory share one clock and one print.
@MainActor @Observable final class LivePrintSession {
    let start = Date.now
    private var pausedClock: Double?
    private var pausedTotal = 0.0
    private var stoppedClock: Double?
    private var restartClock = 0.0

    /// Whether the print was stopped; it stays stopped until it starts over.
    var isStopped: Bool { stoppedClock != nil }

    /// The print at `clock` seconds since the scene opened.
    func print(at clock: Double) -> LivePrint {
        let printing = stoppedClock ?? pausedClock ?? clock
        return LivePrint(elapsed: max(0, printing - pausedTotal - restartClock), clock: clock, isPaused: pausedClock != nil,
                         stoppedFor: stoppedClock.map { max(0, clock - $0) })
    }

    func pause(_ print: LivePrint) {
        guard pausedClock == nil, stoppedClock == nil else { return }
        pausedClock = print.clock
    }

    func resume(_ print: LivePrint) {
        guard let pausedClock else { return }
        pausedTotal += print.clock - pausedClock
        self.pausedClock = nil
    }

    func stop(_ print: LivePrint) {
        resume(print)
        stoppedClock = print.clock
    }

    /// Starts the sample print again from 42%.
    func restart(_ print: LivePrint) {
        pausedClock = nil
        stoppedClock = nil
        pausedTotal = 0
        restartClock = print.clock
    }
}

extension View {
    /// Runs a `LivePrint` for the content: `content(print)` redraws once a second at the motion
    /// speed, holds still in snapshots, and starts over when the scene opens again.
    func livePrint<Content: View>(@ViewBuilder _ content: @escaping (LivePrint) -> Content) -> some View {
        LivePrintHost(session: nil, content: content)
    }

    /// Runs the `session`'s print for the content, so several views show one print, and its
    /// pauses and stops reach all of them.
    func livePrint<Content: View>(_ session: LivePrintSession,
                                  @ViewBuilder _ content: @escaping (LivePrint) -> Content) -> some View {
        LivePrintHost(session: session, content: content)
    }
}

private struct LivePrintHost<Content: View>: View {
    let session: LivePrintSession?
    let content: (LivePrint) -> Content
    @Environment(\.forgeMotion) private var motion
    @Environment(\.isGallerySnapshot) private var isSnapshot
    @State private var ownStart = Date.now

    var body: some View {
        if isSnapshot || motion.speed == 0 {
            // Snapshots hold the opening moment whatever the speed (they run at speed 0); speed 0
            // by itself shows the print finished.
            content(print(at: !isSnapshot && motion.speed == 0 ? LivePrint.secondsToFinish : 0))
        } else {
            let start = session?.start ?? ownStart
            TimelineView(.periodic(from: start, by: 1 / max(motion.speed, 0.25))) { timeline in
                content(print(at: timeline.date.timeIntervalSince(start) * motion.speed))
            }
        }
    }

    private func print(at clock: Double) -> LivePrint {
        session?.print(at: clock) ?? LivePrint(elapsed: clock, clock: clock)
    }
}
