// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Sampo3D

/// The views a plate's View menu offers, as desktop slicers name them. Each is a camera's yaw
/// and pitch (`ViewportCamera`: yaw 0 looks from the front, pitch is above the bed).
public enum StandardView: String, CaseIterable, Sendable, Identifiable {
    case front, back, left, right, top, isometric

    public var id: Self { self }

    /// Radians about +Z, in 0 ..< 2π.
    public var yaw: Float {
        switch self {
        case .front, .top: 0
        case .right: .pi / 2
        case .back: .pi
        case .left: 3 * .pi / 2
        case .isometric: .pi / 4
        }
    }

    /// Radians above the bed. Top stops at the camera's highest pitch, so the view keeps its
    /// up direction.
    public var pitch: Float {
        switch self {
        case .front, .back, .left, .right: 0
        case .top: ViewportCamera.pitchRange.upperBound
        // The true isometric angle: each axis of a cube foreshortened alike.
        case .isometric: atan(1 / Float(2).squareRoot())
        }
    }
}
