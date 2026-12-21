// SPDX-License-Identifier: AGPL-3.0-only
import Sampo3D
import simd

extension Box3 {
    /// The box as Sampo3D's camera frames it, in the same millimeters.
    public var viewportBounds: ViewportBounds {
        ViewportBounds(min: SIMD3<Float>(min), max: SIMD3<Float>(max))
    }
}
