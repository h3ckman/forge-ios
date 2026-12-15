// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// A print that runs while a scene is open: progress ticks, temperatures drift around their
/// targets, layers climb, and after about a minute it finishes. Scenes share it so the dashboard,
/// the accessory and the camera tell the same story. Time follows Tune's motion speed, and
/// stands still in snapshots and under Reduce Motion (the values then hold at their start).
struct LivePrint: Sendable, Equatable {
    /// Seconds since the scene opened, at the motion speed.
    var elapsed: Double

    /// How long the sample print takes to finish once the scene opens.
    static let secondsToFinish = 60.0
    static let startProgress = 0.42
    static let totalLayers = 214
    static let nozzleTarget = 215.0
    static let bedTarget = 60.0

    var isDone: Bool { elapsed >= Self.secondsToFinish }

    /// 0…1.
    var progress: Double {
        min(1, Self.startProgress + (1 - Self.startProgress) * elapsed / Self.secondsToFinish)
    }

    var layer: Int { max(1, Int((progress * Double(Self.totalLayers)).rounded(.down))) }

    /// Minutes left, counting down from 1 h 12 min to none.
    var minutesLeft: Int { isDone ? 0 : max(1, Int((72 * (1 - progress) / (1 - Self.startProgress)).rounded())) }

    /// The nozzle wanders a degree or two around its target, and cools once the print is done.
    var nozzle: Double {
        if isDone { return max(40, Self.nozzleTarget - (elapsed - Self.secondsToFinish) * 3) }
        return Self.nozzleTarget + 1.4 * sin(elapsed * 0.9) + 0.6 * sin(elapsed * 2.3)
    }

    var bed: Double {
        if isDone { return max(30, Self.bedTarget - (elapsed - Self.secondsToFinish) * 0.6) }
        return Self.bedTarget + 0.5 * sin(elapsed * 0.4)
    }

    /// The part-cooling fan, 0…1.
    var fan: Double { isDone ? 0 : 0.8 + 0.05 * sin(elapsed * 0.7) }

    /// The last `count` nozzle readings, a second apart, oldest first: a chart's series.
    func nozzleHistory(count: Int = 60) -> [(second: Int, celsius: Double)] {
        (0..<count).map { index in
            let t = elapsed - Double(count - 1 - index)
            return (index, LivePrint(elapsed: max(0, t)).nozzle)
        }
    }
}

extension View {
    /// Runs a `LivePrint` for the content: `content(print)` redraws once a second at the motion
    /// speed, holds still in snapshots and when motion is reduced, and starts over when the
    /// scene opens again.
    func livePrint<Content: View>(@ViewBuilder _ content: @escaping (LivePrint) -> Content) -> some View {
        LivePrintHost(content: content)
    }
}

private struct LivePrintHost<Content: View>: View {
    let content: (LivePrint) -> Content
    @Environment(\.forgeMotion) private var motion
    @Environment(\.isGallerySnapshot) private var isSnapshot
    @State private var start = Date.now

    var body: some View {
        if isSnapshot || motion.reduced || motion.speed == 0 {
            content(LivePrint(elapsed: motion.speed == 0 ? LivePrint.secondsToFinish : 0))
        } else {
            TimelineView(.periodic(from: start, by: 1 / max(motion.speed, 0.25))) { timeline in
                content(LivePrint(elapsed: timeline.date.timeIntervalSince(start) * motion.speed))
            }
        }
    }
}
