// SPDX-License-Identifier: AGPL-3.0-only
#if canImport(RealityKit)
import Foundation
import RealityKit
import simd

/// RealityKit meshes from Forge geometry, all in plate millimeters (the canvas root scales them).
enum MeshBuilding {
    /// A flat-shaded descriptor: corners repeated per triangle so each face has one normal,
    /// which shows printed facets honestly (STL has no smooth normals anyway).
    static func flatShaded(_ mesh: TriangleMesh, name: String = "object") -> MeshDescriptor {
        flatShaded(corners: (0..<mesh.indices.count).map { mesh.positions[Int(mesh.indices[$0])] }, name: name)
    }

    /// Triangles given as three corners each.
    static func flatShaded(corners: [SIMD3<Float>], name: String) -> MeshDescriptor {
        var normals = [SIMD3<Float>]()
        normals.reserveCapacity(corners.count)
        var t = 0
        while t + 2 < corners.count {
            let c = simd_cross(corners[t + 1] - corners[t], corners[t + 2] - corners[t])
            let n = simd_length(c) > 0 ? simd_normalize(c) : SIMD3<Float>(0, 0, 1)
            normals.append(n); normals.append(n); normals.append(n)
            t += 3
        }
        var d = MeshDescriptor(name: name)
        d.positions = MeshBuffers.Positions(corners)
        d.normals = MeshBuffers.Normals(normals)
        d.primitives = .triangles((0..<UInt32(corners.count)).map { $0 })
        return d
    }

    /// Thin square bars along segments: grid lines and the build volume's edges.
    static func bars(_ segments: [(SIMD3<Float>, SIMD3<Float>)], width: Float, name: String) -> MeshDescriptor {
        var corners: [SIMD3<Float>] = []
        corners.reserveCapacity(segments.count * 36)
        for (a, b) in segments {
            let d = simd_normalize(b - a)
            let helper: SIMD3<Float> = abs(d.z) < 0.9 ? [0, 0, 1] : [1, 0, 0]
            let u = simd_normalize(simd_cross(d, helper)) * width / 2
            let v = simd_normalize(simd_cross(d, u)) * width / 2
            let p = [a - u - v, a + u - v, a + u + v, a - u + v, b - u - v, b + u - v, b + u + v, b - u + v]
            let quads = [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7), (0, 3, 2, 1), (4, 5, 6, 7)]
            for (i, j, k, l) in quads {
                corners += [p[i], p[j], p[k], p[i], p[k], p[l]]
            }
        }
        return flatShaded(corners: corners, name: name)
    }

    /// A torus around +Z with radius 1, smooth-shaded, for rotation rings.
    static func torus(tube: Float = 0.035, segments: Int = 96, sides: Int = 12) -> MeshDescriptor {
        var positions: [SIMD3<Float>] = [], normals: [SIMD3<Float>] = [], indices: [UInt32] = []
        for i in 0..<segments {
            let a = Float(i) / Float(segments) * 2 * .pi
            let ring = SIMD3<Float>(cos(a), sin(a), 0)
            for j in 0..<sides {
                let b = Float(j) / Float(sides) * 2 * .pi
                let n = ring * cos(b) + SIMD3<Float>(0, 0, 1) * sin(b)
                positions.append(ring + n * tube)
                normals.append(n)
            }
        }
        for i in 0..<segments {
            for j in 0..<sides {
                let i2 = (i + 1) % segments, j2 = (j + 1) % sides
                let a = UInt32(i * sides + j), b = UInt32(i2 * sides + j), c = UInt32(i2 * sides + j2), d = UInt32(i * sides + j2)
                indices += [a, b, c, a, c, d]
            }
        }
        var d = MeshDescriptor(name: "ring")
        d.positions = MeshBuffers.Positions(positions)
        d.normals = MeshBuffers.Normals(normals)
        d.primitives = .triangles(indices)
        return d
    }

    /// Grid lines every `step` mm on the bed, with heavier lines every `major` mm.
    static func grid(bed: SIMD2<Double>, step: Double = 10, major: Double = 50) -> (minor: MeshDescriptor, major: MeshDescriptor) {
        var minor: [(SIMD3<Float>, SIMD3<Float>)] = [], majorLines: [(SIMD3<Float>, SIMD3<Float>)] = []
        let z: Float = 0.05
        var x = 0.0
        while x <= bed.x + 1e-9 {
            let seg = (SIMD3<Float>(Float(x), 0, z), SIMD3<Float>(Float(x), Float(bed.y), z))
            if x.truncatingRemainder(dividingBy: major) < 1e-6 { majorLines.append(seg) } else { minor.append(seg) }
            x += step
        }
        var y = 0.0
        while y <= bed.y + 1e-9 {
            let seg = (SIMD3<Float>(0, Float(y), z), SIMD3<Float>(Float(bed.x), Float(y), z))
            if y.truncatingRemainder(dividingBy: major) < 1e-6 { majorLines.append(seg) } else { minor.append(seg) }
            y += step
        }
        return (bars(minor, width: 0.25, name: "grid-minor"), bars(majorLines, width: 0.6, name: "grid-major"))
    }

    /// The twelve edges of a box.
    static func boxEdges(_ b: Box3) -> [(SIMD3<Float>, SIMD3<Float>)] {
        let lo = SIMD3<Float>(b.min), hi = SIMD3<Float>(b.max)
        let c = (0..<8).map { i in SIMD3<Float>(i & 1 == 0 ? lo.x : hi.x, i & 2 == 0 ? lo.y : hi.y, i & 4 == 0 ? lo.z : hi.z) }
        return [(0, 1), (2, 3), (4, 5), (6, 7), (0, 2), (1, 3), (4, 6), (5, 7), (0, 4), (1, 5), (2, 6), (3, 7)].map { (c[$0.0], c[$0.1]) }
    }
}
#endif
