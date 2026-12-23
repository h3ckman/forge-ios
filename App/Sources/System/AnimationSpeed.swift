// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// Our own animations' speed, for studying a transition on a device (forge
/// `docs/research/printed-icon.md`, "Animation speed"). Debug builds only: release and
/// TestFlight builds always run at 1×, with the device's Reduce Motion.
enum AnimationSpeed {
    static let speedKey = "developer.motionSpeed"
    static let reducedKey = "developer.motionReduced"

    /// The policy saved in Settings › Developer › Animation Speed.
    static var current: MotionPolicy {
        #if DEBUG
        let defaults = UserDefaults.standard
        let speed = defaults.object(forKey: speedKey) as? Double ?? 1
        return MotionPolicy(speed: speed, reduced: defaults.bool(forKey: reducedKey))
        #else
        return .standard
        #endif
    }
}

extension MotionPolicy {
    /// "Reduced", "Slow", "Normal" or the speed: "0.5×".
    var name: String {
        if reduced { return String(localized: "Reduced", comment: "Animation speed: our animations play their Reduce Motion version") }
        if speed == 1 { return String(localized: "Normal", comment: "Animation speed: as designed") }
        if speed == MotionPolicy.slowSpeed { return String(localized: "Slow", comment: "Animation speed: five times slower") }
        return "\(speed.formatted(.number.precision(.fractionLength(0...2))))×"
    }
}

extension View {
    /// The motion policy for the whole app: our animations at 1× with the device's Reduce
    /// Motion, or in debug builds at the speed set in Settings › Developer › Animation Speed.
    func appMotionPolicy() -> some View {
        modifier(AppMotionPolicy())
    }
}

private struct AppMotionPolicy: ViewModifier {
    #if DEBUG
    @AppStorage(AnimationSpeed.speedKey) private var speed = 1.0
    @AppStorage(AnimationSpeed.reducedKey) private var reduced = false
    #endif

    func body(content: Content) -> some View {
        #if DEBUG
        content.motionPolicy(speed: speed, reduced: reduced)
        #else
        content.motionPolicy()
        #endif
    }
}
