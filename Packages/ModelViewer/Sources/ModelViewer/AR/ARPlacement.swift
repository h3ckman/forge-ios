// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import simd

/// Where a model goes in an AR scene: life size, standing on the surface it's anchored to.
/// Forge's millimetres, Z-up (D-15) become RealityKit's metres, Y-up; the model's footprint
/// is centered on the anchor and its lowest point touches it, the way it would sit on the bed.
public enum ARPlacement {
    public static let metresPerMillimetre: Float = 0.001

    /// Model mm, Z-up → anchor metres, Y-up, for a mesh with these bounds.
    public static func transform(for bounds: Box3) -> simd_float4x4 {
        let base = SIMD3<Double>(bounds.center.x, bounds.center.y, bounds.min.z)
        let move = simd_float4x4(translation: SIMD3<Float>(-base))
        let s = metresPerMillimetre
        let scale = simd_float4x4(diagonal: SIMD4(s, s, s, 1))
        // A −90° turn about X carries +Z (up in Forge) to +Y (up in RealityKit) and +Y to −Z.
        let turn = simd_float4x4(simd_quatf(angle: -.pi / 2, axis: [1, 0, 0]))
        return turn * scale * move
    }

    /// The model's size as the AR view reads it out: width (X), depth (Y), height (Z), mm.
    public static func readout(for bounds: Box3) -> SIMD3<Double> { bounds.size }
}

extension simd_float4x4 {
    init(translation t: SIMD3<Float>) {
        self = matrix_identity_float4x4
        columns.3 = SIMD4(t.x, t.y, t.z, 1)
    }
}
