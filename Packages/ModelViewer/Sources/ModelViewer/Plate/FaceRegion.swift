// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import simd

/// The triangles that make up one flat face of an object as placed, for highlighting the
/// face a tap picked and the faces lay flat can use.
public enum FaceRegion {
    /// World-space corners (three per triangle) of the triangles facing `normal` that lie in
    /// the plane `dot(normal, p) == offset` (within `tolerance` mm).
    public static func triangles(of object: PlateObject, normal: SIMD3<Double>, offset: Double,
                                 tolerance: Double = 0.05) -> [SIMD3<Float>] {
        let m = object.transform.matrix
        let mf = simd_float4x4(
            SIMD4<Float>(m.columns.0), SIMD4<Float>(m.columns.1), SIMD4<Float>(m.columns.2), SIMD4<Float>(m.columns.3))
        let n = SIMD3<Float>(simd_normalize(normal))
        let flips = simd_determinant(object.transform.linear) < 0
        var result: [SIMD3<Float>] = []
        let mesh = object.mesh
        for t in 0..<mesh.triangleCount {
            let (a, b, c) = mesh.triangle(t)
            let wa = (mf * SIMD4(a, 1)).xyz, wb = (mf * SIMD4(b, 1)).xyz, wc = (mf * SIMD4(c, 1)).xyz
            var cr = simd_cross(wb - wa, wc - wa)
            if flips { cr = -cr }
            let len = simd_length(cr)
            guard len > 1e-9, simd_dot(cr / len, n) > 0.999 else { continue }
            guard abs(Double(simd_dot(n, wa)) - offset) <= tolerance else { continue }
            result.append(wa); result.append(wb); result.append(wc)
        }
        return result
    }

    /// The face a hit landed on.
    public static func triangles(of object: PlateObject, hit: PlateHit) -> [SIMD3<Float>] {
        triangles(of: object, normal: hit.normal, offset: simd_dot(hit.normal, hit.point))
    }

    /// The faces lay flat could use (largest first), each as its triangles.
    public static func restingFaces(of object: PlateObject, limit: Int = 8) -> [[SIMD3<Float>]] {
        let m = object.transform.matrix
        return FlatFaces.candidates(of: object).prefix(limit).map { candidate in
            // The supporting plane's offset: the furthest vertex along the normal.
            var offset = -Double.infinity
            let l = object.transform.linear
            for p in object.mesh.positions {
                offset = max(offset, simd_dot(candidate.normal, l * SIMD3<Double>(p)))
            }
            offset += simd_dot(candidate.normal, SIMD3(m.columns.3.x, m.columns.3.y, m.columns.3.z))
            return triangles(of: object, normal: candidate.normal, offset: offset)
        }
    }
}

extension SIMD4 where Scalar == Float {
    var xyz: SIMD3<Float> { SIMD3(x, y, z) }
}
