// SPDX-License-Identifier: MPL-2.0
import Foundation

/// A point or direction in millimeters, Z up (forge D-15), once a mesh is in print space.
public typealias Vec3 = SIMD3<Double>

@inline(__always) func dot(_ a: Vec3, _ b: Vec3) -> Double { a.x * b.x + a.y * b.y + a.z * b.z }
@inline(__always) func cross(_ a: Vec3, _ b: Vec3) -> Vec3 {
    Vec3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x)
}
@inline(__always) func length(_ a: Vec3) -> Double { dot(a, a).squareRoot() }
@inline(__always) func normalized(_ a: Vec3) -> Vec3 {
    let l = length(a)
    return l > 0 ? a / l : .zero
}

/// One triangle: three vertex indices, counter-clockwise seen from outside.
public struct Face: Hashable, Sendable, Codable {
    public var a: Int
    public var b: Int
    public var c: Int

    public init(_ a: Int, _ b: Int, _ c: Int) {
        self.a = a
        self.b = b
        self.c = c
    }

    public var indices: [Int] { [a, b, c] }
    public var flipped: Face { Face(a, c, b) }

    /// The directed edges, in winding order.
    var edges: [(Int, Int)] { [(a, b), (b, c), (c, a)] }

    var isDegenerate: Bool { a == b || b == c || c == a }
}

/// An axis-aligned box.
public struct Bounds: Hashable, Sendable, Codable {
    public var min: Vec3
    public var max: Vec3

    public init(min: Vec3, max: Vec3) {
        self.min = min
        self.max = max
    }

    public static let empty = Bounds(min: Vec3(repeating: .infinity), max: Vec3(repeating: -.infinity))
    public var isEmpty: Bool { min.x > max.x || min.y > max.y || min.z > max.z }
    public var size: Vec3 { isEmpty ? .zero : max - min }
    public var center: Vec3 { (min + max) / 2 }
    public var diagonal: Double { length(size) }

    public mutating func include(_ p: Vec3) {
        min = Vec3(Swift.min(min.x, p.x), Swift.min(min.y, p.y), Swift.min(min.z, p.z))
        max = Vec3(Swift.max(max.x, p.x), Swift.max(max.y, p.y), Swift.max(max.z, p.z))
    }
}

/// An indexed triangle mesh. A value type: every operation returns a new mesh, so a recipe can
/// be replayed step by step and any step's result kept.
public struct Mesh: Hashable, Sendable {
    public var positions: [Vec3]
    public var faces: [Face]

    public init(positions: [Vec3] = [], faces: [Face] = []) {
        self.positions = positions
        self.faces = faces
    }

    public var triangleCount: Int { faces.count }
    public var isEmpty: Bool { faces.isEmpty }

    public var bounds: Bounds {
        var box = Bounds.empty
        for f in faces { for i in f.indices { box.include(positions[i]) } }
        return box
    }

    /// The corners of a face.
    @inline(__always) public func corners(_ f: Face) -> (Vec3, Vec3, Vec3) {
        (positions[f.a], positions[f.b], positions[f.c])
    }

    /// Twice the area, along the face's normal.
    @inline(__always) func areaVector(_ f: Face) -> Vec3 {
        let (p, q, r) = corners(f)
        return cross(q - p, r - p)
    }

    public func normal(of f: Face) -> Vec3 { normalized(areaVector(f)) }
    public func area(of f: Face) -> Double { length(areaVector(f)) / 2 }

    /// Signed enclosed volume (divergence theorem): positive when the faces point outward.
    /// Meaningful for closed meshes.
    public var signedVolume: Double {
        var v = 0.0
        for f in faces {
            let (p, q, r) = corners(f)
            v += dot(p, cross(q, r))
        }
        return v / 6
    }

    public var surfaceArea: Double { faces.reduce(0) { $0 + area(of: $1) } }

    /// Every vertex through `transform`.
    public func mapped(_ transform: (Vec3) -> Vec3) -> Mesh {
        Mesh(positions: positions.map(transform), faces: faces)
    }

    /// Drops vertices no face uses and renumbers the rest.
    public func compacted() -> Mesh {
        var remap = [Int](repeating: -1, count: positions.count)
        var newPositions: [Vec3] = []
        newPositions.reserveCapacity(positions.count)
        func index(_ i: Int) -> Int {
            if remap[i] < 0 {
                remap[i] = newPositions.count
                newPositions.append(positions[i])
            }
            return remap[i]
        }
        let newFaces = faces.map { Face(index($0.a), index($0.b), index($0.c)) }
        return Mesh(positions: newPositions, faces: newFaces)
    }
}
