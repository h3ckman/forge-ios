// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// Snapping for gizmo drags. On by default for fingers (touch is imprecise); finer with the
/// Pencil; off with the toggle (or ⇧ held on a keyboard). Numeric entry never snaps.
/// Steps from the review of desktop slicers and Shapr3D/Cura (forge docs/research/ux-landscape.md).
public struct Snapping: Sendable, Hashable {
    public var isEnabled = true
    /// mm per step while moving.
    public var move = 1.0
    /// Degrees per step while rotating.
    public var rotate = 15.0
    /// Fraction per step while scaling (0.05 = 5 %).
    public var scale = 0.05

    public init() {}

    /// Finer steps for the Pencil: 0.1 mm, 1°, 1 %.
    public static let fine: Snapping = {
        var s = Snapping()
        s.move = 0.1
        s.rotate = 1
        s.scale = 0.01
        return s
    }()

    public func snapMove(_ d: Double) -> Double { isEnabled ? Self.round(d, move) : d }
    public func snapAngle(degrees a: Double) -> Double { isEnabled ? Self.round(a, rotate) : a }
    /// Snaps a scale factor (1 = unchanged) to steps of `scale`.
    public func snapScale(_ f: Double) -> Double {
        guard isEnabled else { return f }
        return Swift.max(scale, Self.round(f, scale))
    }

    static func round(_ v: Double, _ step: Double) -> Double {
        step > 0 ? (v / step).rounded() * step : v
    }
}
