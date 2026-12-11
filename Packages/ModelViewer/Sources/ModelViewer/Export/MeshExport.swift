// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import simd

/// Writes meshes for other programs: the slicer reads the plate as a binary STL.
public enum MeshExport {
    /// A binary STL: an 80-byte header, the triangle count, then 50 bytes per triangle
    /// (normal, three corners, attribute count), little-endian, millimeters.
    public static func binarySTL(_ mesh: TriangleMesh, header: String = "Forge") -> Data {
        let count = mesh.triangleCount
        var data = Data(count: 84 + 50 * count)
        data.withUnsafeMutableBytes { raw in
            let bytes = raw.baseAddress!
            let title = Array(header.utf8.prefix(80))
            for (i, b) in title.enumerated() { bytes.storeBytes(of: b, toByteOffset: i, as: UInt8.self) }
            bytes.storeBytes(of: UInt32(count).littleEndian, toByteOffset: 80, as: UInt32.self)
            var offset = 84
            func put(_ v: SIMD3<Float>) {
                for k in 0..<3 {
                    bytes.storeBytes(of: v[k].bitPattern.littleEndian, toByteOffset: offset, as: UInt32.self)
                    offset += 4
                }
            }
            for t in 0..<count {
                let (a, b, c) = mesh.triangle(t)
                let n = simd_cross(b - a, c - a)
                let length = simd_length(n)
                put(length > 0 ? n / length : .zero)
                put(a)
                put(b)
                put(c)
                offset += 2  // attribute byte count, zero
            }
        }
        return data
    }

    /// Every object on the plate where it sits, as one mesh in printer millimeters (Z up).
    public static func placedMesh(of plate: Plate) -> TriangleMesh {
        TriangleMesh.merged(plate.objects.map { $0.mesh.transformed(by: $0.transform.matrix) })
    }
}
