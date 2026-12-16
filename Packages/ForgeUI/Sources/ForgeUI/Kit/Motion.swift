// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import SwiftUI

/// How the kit's own motion plays (`docs/ui-rules.md` rules 38–40; forge
/// `docs/research/printed-icon.md`, "Animation speed"). One value, set once at the root with
/// `motionPolicy(speed:reduced:)` and read from `\.forgeMotion`. Native motion follows the
/// device; only our animations read this.
///
/// Reduce Motion always wins: `reduced` is true when the device's Reduce Motion is on or the
/// app asks for it, and no speed turns motion back on. Our patterns read `forgeMotion`, never
/// `accessibilityReduceMotion` directly.
public struct MotionPolicy: Sendable, Equatable {
    /// 1 is as designed, 0.5 half speed, 2 twice; 0 finishes our animations at once.
    public var speed: Double
    /// Play the Reduce Motion version: a fade, or nothing.
    public var reduced: Bool

    public init(speed: Double = 1, reduced: Bool = false) {
        self.speed = speed
        self.reduced = reduced
    }

    public static let standard = MotionPolicy()

    /// Slow: five times slower, to study a transition.
    public static let slowSpeed = 0.2

    /// `animation` at this speed, or nil (no animation: the change lands at once) when motion is
    /// reduced or the speed is 0.
    public func resolve(_ animation: Animation) -> Animation? {
        guard !reduced, speed > 0 else { return nil }
        return speed == 1 ? animation : animation.speed(speed)
    }

    /// A token duration at this speed, for our own timers and delays; 0 when animations finish
    /// at once.
    public func duration(_ seconds: Double) -> Double {
        speed > 0 ? seconds / speed : 0
    }

    /// The speed a launch argument asks for: `-ForgeMotionSpeed 0` finishes our animations at
    /// once in UI tests.
    public static func launchSpeed(_ arguments: [String] = ProcessInfo.processInfo.arguments) -> Double? {
        guard let index = arguments.firstIndex(of: "-ForgeMotionSpeed"), arguments.indices.contains(index + 1) else { return nil }
        return Double(arguments[index + 1])
    }
}

public extension EnvironmentValues {
    /// How the kit's own motion plays; set once at the root with `motionPolicy(speed:reduced:)`.
    @Entry var forgeMotion: MotionPolicy = .standard
}

public extension View {
    /// Sets the motion policy for everything inside: our animations at `speed`, or their Reduce
    /// Motion version when `reduced` or the device's Reduce Motion is on. A
    /// `-ForgeMotionSpeed` launch argument overrides the speed.
    func motionPolicy(speed: Double = 1, reduced: Bool = false) -> some View {
        modifier(SetsMotionPolicy(speed: speed, reduced: reduced))
    }

    /// Animates changes to `value` with our motion policy, and not at all when motion is
    /// reduced (rule 39). Use it for the kit's own motion; system transitions follow the system.
    func paced<V: Equatable>(_ animation: Animation = .forge(), value: V) -> some View {
        modifier(PacedAnimation(animation: animation, value: value))
    }
}

private struct SetsMotionPolicy: ViewModifier {
    let speed: Double
    let reduced: Bool
    @Environment(\.accessibilityReduceMotion) private var deviceReducesMotion

    func body(content: Content) -> some View {
        content.environment(\.forgeMotion, MotionPolicy(speed: MotionPolicy.launchSpeed() ?? speed,
                                                         reduced: reduced || deviceReducesMotion))
    }
}

private struct PacedAnimation<V: Equatable>: ViewModifier {
    let animation: Animation
    let value: V
    @Environment(\.forgeMotion) private var motion

    func body(content: Content) -> some View {
        content.animation(motion.resolve(animation), value: value)
    }
}
