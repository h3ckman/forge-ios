// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// How the kit's own motion plays (`docs/ui-rules.md` rules 38–40). Normal is the default;
/// Slow plays it five times slower, to study a transition; Reduced plays the Reduce Motion
/// version. The system's Reduce Motion setting always wins over Normal and Slow.
public enum MotionPace: String, CaseIterable, Sendable, Identifiable {
    case normal, slow, reduced
    public var id: String { rawValue }

    /// How many times slower Slow plays.
    public static let slowFactor = 5.0

    /// `animation` at this pace, or nil (no animation) when motion is reduced.
    public func resolve(_ animation: Animation, reduceMotion: Bool) -> Animation? {
        if reduceMotion || self == .reduced { return nil }
        return self == .slow ? animation.speed(1 / Self.slowFactor) : animation
    }
}

public extension EnvironmentValues {
    /// The pace of the kit's own motion; the Gallery's Motion switch sets it.
    @Entry var motionPace: MotionPace = .normal
}

public extension View {
    /// Animates changes to `value` at the environment's pace, and not at all with Reduce Motion
    /// (rule 39). Use it for the kit's own motion; system transitions follow the system.
    func paced<V: Equatable>(_ animation: Animation = .forge(), value: V) -> some View {
        modifier(PacedAnimation(animation: animation, value: value))
    }
}

private struct PacedAnimation<V: Equatable>: ViewModifier {
    let animation: Animation
    let value: V
    @Environment(\.motionPace) private var pace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.animation(pace.resolve(animation, reduceMotion: reduceMotion), value: value)
    }
}
