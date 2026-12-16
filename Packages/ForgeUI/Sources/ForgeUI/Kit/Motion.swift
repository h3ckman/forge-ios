// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import SwiftUI

/// How the kit's own motion plays (`docs/conventions/ui.md` rules 38–40; forge
/// `docs/research/printed-icon.md`, "Animation speed"). One value, set once at the root with
/// `motionPolicy(speed:reduced:)` and read from `\.forgeMotion`. Native motion follows the
/// device; only our animations read this.
///
/// Reduce Motion always wins: `reduced` is true when the device's Reduce Motion is on or the
/// app asks for it, and no speed turns movement back on. With it, movement becomes a quick fade
/// and decorative loops stop (HIG Accessibility). Our patterns read `forgeMotion`, never
/// `accessibilityReduceMotion` directly.
public struct MotionPolicy: Sendable, Equatable {
    /// 1 is as designed, 0.5 half speed, 2 twice; 0 finishes our animations at once.
    public var speed: Double
    /// Play the Reduce Motion version: a quick fade instead of movement, and no decorative loops.
    public var reduced: Bool

    public init(speed: Double = 1, reduced: Bool = false) {
        self.speed = speed
        self.reduced = reduced
    }

    public static let standard = MotionPolicy()

    /// Slow: five times slower, to study a transition.
    public static let slowSpeed = 0.2

    /// The timing that stands in for movement under Reduce Motion.
    public static let reducedAnimation = Animation.easeInOut(duration: Tokens.Motion.Duration.quick)

    /// `animation` at this speed, a quick fade's timing when motion is reduced, or nil (the
    /// change lands at once) when the speed is 0.
    public func resolve(_ animation: Animation) -> Animation? {
        guard speed > 0 else { return nil }
        let played = reduced ? Self.reducedAnimation : animation
        return speed == 1 ? played : played.speed(speed)
    }

    /// `animation` for a change that moves, scales or turns something: nil when motion is
    /// reduced, so it lands at once, and otherwise as `resolve(_:)` plays it. Fades and color
    /// changes use `resolve(_:)`; insertions go through `transition(_:)`.
    public func resolveMovement(_ animation: Animation) -> Animation? {
        reduced ? nil : resolve(animation)
    }

    /// `transition`, or a fade in its place when motion is reduced, so nothing moves or scales.
    public func transition(_ transition: AnyTransition) -> AnyTransition {
        reduced ? .opacity : transition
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
    /// How the kit's own motion plays: the policy set with `motionPolicy(speed:reduced:)`,
    /// reduced whenever the device's Reduce Motion is on, so previews, widgets and apps without
    /// the modifier follow the device too.
    var forgeMotion: MotionPolicy {
        get {
            var policy = requestedMotion
            policy.reduced = policy.reduced || accessibilityReduceMotion
            return policy
        }
        set { requestedMotion = newValue }
    }
}

extension EnvironmentValues {
    @Entry var requestedMotion: MotionPolicy = .standard
}

public extension View {
    /// Sets the motion policy for everything inside: our animations at `speed`, or their Reduce
    /// Motion version when `reduced` or the device's Reduce Motion is on. A
    /// `-ForgeMotionSpeed` launch argument overrides the speed.
    func motionPolicy(speed: Double = 1, reduced: Bool = false) -> some View {
        environment(\.forgeMotion, MotionPolicy(speed: MotionPolicy.launchSpeed() ?? speed, reduced: reduced))
    }

    /// Animates changes to `value` with our motion policy (rule 39). With Reduce Motion, a change
    /// that `moves` (position, size, rotation) lands at once, and any other change fades quickly.
    /// Use it for the kit's own motion; system transitions follow the system.
    func paced<V: Equatable>(_ animation: Animation = .forge(), value: V, moves: Bool = false) -> some View {
        modifier(PacedAnimation(animation: animation, value: value, moves: moves))
    }
}

private struct PacedAnimation<V: Equatable>: ViewModifier {
    let animation: Animation
    let value: V
    let moves: Bool
    @Environment(\.forgeMotion) private var motion

    func body(content: Content) -> some View {
        content.animation(moves ? motion.resolveMovement(animation) : motion.resolve(animation), value: value)
    }
}
