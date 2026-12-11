// SPDX-License-Identifier: MPL-2.0
import Foundation

/// A plane through `point`; `normal` points to the side that's kept.
public struct Plane: Codable, Sendable, Hashable {
    public var point: Vec3
    public var normal: Vec3

    public init(point: Vec3, normal: Vec3) {
        self.point = point
        self.normal = normalized(normal)
    }

    /// The horizontal plane at height `z`, keeping what's above.
    public static func horizontal(z: Double) -> Plane { Plane(point: Vec3(0, 0, z), normal: Vec3(0, 0, 1)) }

    @inline(__always) func distance(_ p: Vec3) -> Double { dot(p - point, normal) }

    private enum CodingKeys: String, CodingKey { case point, normal }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let point = try c.decode([Double].self, forKey: .point)
        let normal = try c.decode([Double].self, forKey: .normal)
        guard point.count == 3, normal.count == 3 else {
            throw DecodingError.dataCorruptedError(forKey: .point, in: c, debugDescription: "A plane needs three numbers for its point and its normal.")
        }
        self.init(point: Vec3(point[0], point[1], point[2]), normal: Vec3(normal[0], normal[1], normal[2]))
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode([point.x, point.y, point.z], forKey: .point)
        try c.encode([normal.x, normal.y, normal.z], forKey: .normal)
    }
}

/// What a plane cut did.
public struct CutReport: Codable, Sendable, Hashable {
    /// Closed loops where the plane met the surface, each capped flat.
    public var cappedLoops: Int
    /// Loops that didn't close (the surface had a hole at the plane); repair closes them.
    public var openLoops: Int
    public var capArea: Double
}

extension Mesh {
    /// Keeps the part on the normal's side of `plane` and closes the cut with flat caps, so a
    /// watertight mesh stays watertight and gains a flat face on the plane: the base to print
    /// on. Faces exactly in the plane are replaced by the cap.
    public func cut(by plane: Plane) -> (mesh: Mesh, report: CutReport) {
        let scale = Swift.max(bounds.diagonal, 1)
        let epsilon = scale * 1e-9
        var positions = self.positions
        var distance = positions.map { plane.distance($0) }
        for i in distance.indices where abs(distance[i]) < epsilon { distance[i] = 0 }
        var onPlane = distance.map { $0 == 0 }

        var crossings: [EdgeKey: Int] = [:]
        func crossing(_ i: Int, _ j: Int) -> Int {
            let key = EdgeKey(i, j)
            if let k = crossings[key] { return k }
            let t = distance[i] / (distance[i] - distance[j])
            let p = positions[i] + (positions[j] - positions[i]) * t
            positions.append(p)
            distance.append(0)
            onPlane.append(true)
            crossings[key] = positions.count - 1
            return positions.count - 1
        }

        var kept: [Face] = []
        kept.reserveCapacity(faces.count)
        for f in faces {
            let ids = f.indices
            let d = ids.map { distance[$0] }
            if d.allSatisfy({ $0 >= 0 }) {
                if d.allSatisfy({ $0 == 0 }) { continue }
                kept.append(f)
                continue
            }
            if d.allSatisfy({ $0 <= 0 }) { continue }
            // Clip the triangle to the kept side, corner by corner.
            var polygon: [Int] = []
            for k in 0..<3 {
                let i = ids[k], j = ids[(k + 1) % 3]
                let di = distance[i], dj = distance[j]
                if di >= 0 { polygon.append(i) }
                if (di > 0 && dj < 0) || (di < 0 && dj > 0) { polygon.append(crossing(i, j)) }
            }
            for k in 1..<Swift.max(1, polygon.count - 1) {
                let face = Face(polygon[0], polygon[k], polygon[k + 1])
                if !face.isDegenerate { kept.append(face) }
            }
        }

        var mesh = Mesh(positions: positions, faces: kept)
        // Rims on the plane: edges used once whose ends both lie in it. The cap runs each the
        // other way.
        var count: [EdgeKey: Int] = [:]
        for f in kept { for (u, v) in f.edges { count[EdgeKey(u, v), default: 0] += 1 } }
        var links: [Int: [Int]] = [:]
        var rimEdges = 0
        for f in kept {
            for (u, v) in f.edges where count[EdgeKey(u, v)] == 1 && onPlane[u] && onPlane[v] {
                links[v, default: []].append(u)
                rimEdges += 1
            }
        }
        let loops = Self.chainLoops(links)
        let closedEdges = loops.reduce(0) { $0 + $1.count }

        // Cap in the plane's own coordinates. Seen from the kept side looking down the normal,
        // the cap faces away (−normal), so project with the normal reversed.
        let (u, v) = Triangulation.basis(normal: -plane.normal)
        let flatLoops = loops.map { loop in loop.map { (id: $0, p: SIMD2(dot(positions[$0], u), dot(positions[$0], v))) } }
        var capArea = 0.0
        var depth = [Int](repeating: 0, count: flatLoops.count)
        for (i, loop) in flatLoops.enumerated() {
            let probe = loop[0].p
            for (j, other) in flatLoops.enumerated() where i != j && Triangulation.contains(other.map(\.p), probe) {
                depth[i] += 1
            }
        }
        for (i, loop) in flatLoops.enumerated() where depth[i] % 2 == 0 {
            let outline = Triangulation.signedArea(loop.map(\.p)) >= 0 ? loop : loop.reversed()
            let holes: [[(id: Int, p: SIMD2<Double>)]] = flatLoops.indices.compactMap { j in
                guard depth[j] == depth[i] + 1, Triangulation.contains(loop.map(\.p), flatLoops[j][0].p) else { return nil }
                let hole = flatLoops[j]
                return Triangulation.signedArea(hole.map(\.p)) <= 0 ? hole : hole.reversed()
            }
            capArea += abs(Triangulation.signedArea(outline.map(\.p))) / 2
            for hole in holes { capArea -= abs(Triangulation.signedArea(hole.map(\.p))) / 2 }
            for (a, b, c) in Triangulation.triangulate(outline: outline, holes: holes) {
                mesh.faces.append(Face(a, b, c))
            }
        }
        let openLoops = closedEdges < rimEdges ? 1 : 0
        return (mesh.compacted(), CutReport(cappedLoops: loops.count, openLoops: openLoops, capArea: capArea))
    }
}

/// Where to cut for a flat base, when the person hasn't said.
public enum BaseSuggestion {
    /// The height of the lowest flat region: a scan of something standing on a table ends in a
    /// ragged rim or a patch of tabletop at its foot. Looks at near-horizontal faces in the
    /// lowest fifth of the height, area-weighted in 0.5 mm bands, and picks the band with the
    /// most area, nudged up by `clearance` so the cut passes through solid material. With no
    /// flat region it suggests `fallbackShare` of the height above the bottom.
    public static func plane(for mesh: Mesh, clearance: Double = 0.2, fallbackShare: Double = 0.01) -> Plane {
        let b = mesh.bounds
        guard !b.isEmpty else { return .horizontal(z: 0) }
        let height = b.size.z
        let band = 0.5
        let limit = b.min.z + height * 0.2
        var areaByBand: [Int: Double] = [:]
        for f in mesh.faces {
            let (p, q, r) = mesh.corners(f)
            let center = (p + q + r) / 3
            guard center.z <= limit else { continue }
            let n = mesh.normal(of: f)
            guard abs(n.z) > 0.94 else { continue }  // within about 20° of flat
            areaByBand[Int(((center.z - b.min.z) / band).rounded(.down)), default: 0] += mesh.area(of: f)
        }
        let footprint = b.size.x * b.size.y
        if let (index, area) = areaByBand.max(by: { $0.value < $1.value || ($0.value == $1.value && $0.key > $1.key) }),
           area >= footprint * 0.02 {
            let z = b.min.z + (Double(index) + 1) * band + clearance
            return .horizontal(z: Swift.min(z, b.min.z + height * 0.25))
        }
        return .horizontal(z: b.min.z + height * fallbackShare)
    }
}
