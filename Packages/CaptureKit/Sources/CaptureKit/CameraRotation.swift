// SPDX-License-Identifier: MPL-2.0
import Foundation
import ImageIO

/// ARKit's view rotation angle (iOS 27, `ARSession.viewRotationAngle`): the clockwise turn,
/// in degrees, that keeps the landscape sensor image level with the horizon: 0 landscape
/// right, 90 portrait, 180 landscape left, 270 upside down.
public enum CameraRotation {
    /// The EXIF orientation that shows a sensor image upright at `degrees`, to the nearest
    /// quarter turn. `nil` for an angle ARKit doesn't know yet (NaN).
    public static func exifOrientation(forViewRotationAngle degrees: Double) -> CGImagePropertyOrientation? {
        guard degrees.isFinite else { return nil }
        let quarter = (Int((degrees / 90).rounded()) % 4 + 4) % 4
        switch quarter {
        case 0: return .up
        case 1: return .right
        case 2: return .down
        default: return .left
        }
    }
}
