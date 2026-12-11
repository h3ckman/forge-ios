// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import simd

/// Where a model goes in an AR scene: life size, standing on the surface it's placed on.
/// Forge's millimetres, Z-up (D-15) become USD's and RealityKit's metres, Y-up; the model's
/// footprint is centered on the origin and its lowest point touches it, the way it would sit
/// on the bed. AR Quick Look puts the scene's origin on the surface it finds.
public enum ARPlacement {
    public static let metresPerMillimetre: Float = 0.001

    /// Model mm, Z-up → metres, Y-up, for a mesh with these bounds.
    public static func transform(for bounds: Box3) -> simd_float4x4 {
        let base = SIMD3<Double>(bounds.center.x, bounds.center.y, bounds.min.z)
        let move = simd_float4x4(translation: SIMD3<Float>(-base))
        let s = metresPerMillimetre
        let scale = simd_float4x4(diagonal: SIMD4(s, s, s, 1))
        // A −90° turn about X carries +Z (up in Forge) to +Y (up in USD) and +Y to −Z.
        let turn = simd_float4x4(simd_quatf(angle: -.pi / 2, axis: [1, 0, 0]))
        return turn * scale * move
    }

    /// `mesh` (mm, Z-up) with `transform(for:)` baked into its vertices, so the exported file
    /// needs no transforms and no unit metadata to come out life size.
    public static func placedMesh(_ mesh: TriangleMesh) -> TriangleMesh {
        let m = transform(for: mesh.bounds)
        return mesh.transformed(by: simd_double4x4(
            SIMD4<Double>(m.columns.0), SIMD4<Double>(m.columns.1),
            SIMD4<Double>(m.columns.2), SIMD4<Double>(m.columns.3)))
    }
}

extension simd_float4x4 {
    init(translation t: SIMD3<Float>) {
        self = matrix_identity_float4x4
        columns.3 = SIMD4(t.x, t.y, t.z, 1)
    }
}
