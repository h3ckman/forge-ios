// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Synchronization
import simd

/// An axis-aligned box in millimeters.
public struct Box3: Sendable, Hashable {
    public var min: SIMD3<Double>
    public var max: SIMD3<Double>

    public init(min: SIMD3<Double>, max: SIMD3<Double>) {
        self.min = min
        self.max = max
    }

    /// A box that contains nothing; `formUnion` with any point makes it that point.
    public static let empty = Box3(min: SIMD3(repeating: .infinity), max: SIMD3(repeating: -.infinity))

    public var isEmpty: Bool { min.x > max.x || min.y > max.y || min.z > max.z }
    public var size: SIMD3<Double> { isEmpty ? .zero : max - min }
    public var center: SIMD3<Double> { (min + max) / 2 }

    public mutating func formUnion(_ p: SIMD3<Double>) {
        min = simd_min(min, p)
        max = simd_max(max, p)
    }

    public func union(_ other: Box3) -> Box3 {
        Box3(min: simd_min(min, other.min), max: simd_max(max, other.max))
    }

    public func offset(by d: SIMD3<Double>) -> Box3 { Box3(min: min + d, max: max + d) }

    /// Whether `other` lies inside this box, allowing `tolerance` mm on every side.
    public func contains(_ other: Box3, tolerance: Double = 0) -> Bool {
        all(other.min .>= min - tolerance) && all(other.max .<= max + tolerance)
    }

    /// Whether the two boxes overlap in X and Y (their footprints on the bed).
    public func footprintIntersects(_ other: Box3) -> Bool {
        min.x < other.max.x && other.min.x < max.x && min.y < other.max.y && other.min.y < max.y
    }
}

/// A triangle mesh in millimeters, Z-up (D-15). Immutable and shared between plate
/// snapshots, so undo history costs one reference per object, not a copy of the mesh.
public final class TriangleMesh: Sendable {
    /// Vertex positions, mm.
    public let positions: [SIMD3<Float>]
    /// Three indices per triangle, counter-clockwise seen from outside.
    public let indices: [UInt32]
    /// The bounds of `positions`.
    public let bounds: Box3
    /// Recent `bounds(linear:)` results. Fit checks, the inspector and VoiceOver ask for the
    /// same rotation and scale many times while only the position changes, and each answer
    /// is a pass over every vertex.
    private let linearBounds = Mutex<[(linear: simd_double3x3, bounds: Box3)]>([])

    public init(positions: [SIMD3<Float>], indices: [UInt32]) {
        self.positions = positions
        self.indices = indices
        var box = Box3.empty
        for p in positions { box.formUnion(SIMD3<Double>(p)) }
        bounds = box
    }

    /// The bounds of every vertex after `linear` (rotation and scale, no translation).
    public func bounds(linear l: simd_double3x3) -> Box3 {
        if let hit = linearBounds.withLock({ $0.first { $0.linear == l }?.bounds }) { return hit }
        // Float math for speed on large meshes; the error (< 1 µm at bed scale) is far below a layer.
        let lf = simd_float3x3(SIMD3<Float>(l.columns.0), SIMD3<Float>(l.columns.1), SIMD3<Float>(l.columns.2))
        var lo = SIMD3<Float>(repeating: .infinity), hi = SIMD3<Float>(repeating: -.infinity)
        for p in positions {
            let q = lf * p
            lo = simd_min(lo, q)
            hi = simd_max(hi, q)
        }
        let box = lo.x <= hi.x ? Box3(min: SIMD3<Double>(lo), max: SIMD3<Double>(hi)) : .empty
        linearBounds.withLock { cache in
            cache.insert((l, box), at: 0)
            if cache.count > 4 { cache.removeLast() }
        }
        return box
    }

    public var triangleCount: Int { indices.count / 3 }
    public var isEmpty: Bool { indices.isEmpty }

    /// The three corners of triangle `i`.
    @inline(__always)
    public func triangle(_ i: Int) -> (SIMD3<Float>, SIMD3<Float>, SIMD3<Float>) {
        (positions[Int(indices[3 * i])], positions[Int(indices[3 * i + 1])], positions[Int(indices[3 * i + 2])])
    }

    /// Enclosed volume in mm³ (from the divergence theorem; meaningful for closed meshes).
    public var volume: Double {
        var v = 0.0
        for t in 0..<triangleCount {
            let (a, b, c) = triangle(t)
            v += Double(simd_dot(a, simd_cross(b, c)))
        }
        return abs(v) / 6
    }

    /// The same mesh moved so the center of its bounds is the origin. Imported meshes are
    /// stored this way: an object's position is then the center of its bounds.
    public func centered() -> (mesh: TriangleMesh, offset: SIMD3<Double>) {
        let c = bounds.center
        guard simd_length(c) > 1e-9 else { return (self, .zero) }
        let cf = SIMD3<Float>(c)
        return (TriangleMesh(positions: positions.map { $0 - cf }, indices: indices), c)
    }

    /// The mesh with every vertex transformed (used to bake 3MF item transforms).
    public func transformed(by m: simd_double4x4) -> TriangleMesh {
        let flips = simd_determinant(m) < 0
        let moved = positions.map { p -> SIMD3<Float> in
            let q = m * SIMD4<Double>(SIMD3<Double>(p), 1)
            return SIMD3<Float>(Float(q.x), Float(q.y), Float(q.z))
        }
        guard flips else { return TriangleMesh(positions: moved, indices: indices) }
        // A mirroring transform turns triangles inside out; swap two corners to keep them outward.
        var swapped = indices
        for t in 0..<(swapped.count / 3) { swapped.swapAt(3 * t + 1, 3 * t + 2) }
        return TriangleMesh(positions: moved, indices: swapped)
    }

    /// Several meshes as one (3MF components, OBJ groups).
    public static func merged(_ meshes: [TriangleMesh]) -> TriangleMesh {
        guard meshes.count != 1 else { return meshes[0] }
        var positions: [SIMD3<Float>] = []
        var indices: [UInt32] = []
        positions.reserveCapacity(meshes.reduce(0) { $0 + $1.positions.count })
        indices.reserveCapacity(meshes.reduce(0) { $0 + $1.indices.count })
        for mesh in meshes {
            let base = UInt32(positions.count)
            positions.append(contentsOf: mesh.positions)
            indices.append(contentsOf: mesh.indices.map { $0 + base })
        }
        return TriangleMesh(positions: positions, indices: indices)
    }

    /// An axis-aligned box from `min` to `max` (the sample calibration cube, tests).
    public static func box(size: SIMD3<Float>) -> TriangleMesh {
        let h = size / 2
        let p: [SIMD3<Float>] = [
            [-h.x, -h.y, -h.z], [h.x, -h.y, -h.z], [h.x, h.y, -h.z], [-h.x, h.y, -h.z],
            [-h.x, -h.y, h.z], [h.x, -h.y, h.z], [h.x, h.y, h.z], [-h.x, h.y, h.z],
        ]
        let i: [UInt32] = [
            0, 2, 1, 0, 3, 2,  // bottom (−Z)
            4, 5, 6, 4, 6, 7,  // top (+Z)
            0, 1, 5, 0, 5, 4,  // front (−Y)
            2, 3, 7, 2, 7, 6,  // back (+Y)
            1, 2, 6, 1, 6, 5,  // right (+X)
            3, 0, 4, 3, 4, 7,  // left (−X)
        ]
        return TriangleMesh(positions: p, indices: i)
    }
}
