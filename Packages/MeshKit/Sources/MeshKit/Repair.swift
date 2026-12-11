// SPDX-License-Identifier: MPL-2.0
import Foundation

/// How hard to repair. The defaults suit a photogrammetry scan in millimeters.
public struct RepairOptions: Codable, Sendable, Hashable {
    /// Corners closer than this (mm) become one vertex. Scans split vertices along texture
    /// seams; welding them is what makes the surface one piece.
    public var weldTolerance: Double
    /// Pieces with fewer faces than this share of the largest piece are dropped (floating
    /// specks of background). 0 keeps everything.
    public var minimumComponentShare: Double
    /// Fill every hole, so the mesh closes.
    public var fillHoles: Bool

    public init(weldTolerance: Double = 0.001, minimumComponentShare: Double = 0.01, fillHoles: Bool = true) {
        self.weldTolerance = weldTolerance
        self.minimumComponentShare = minimumComponentShare
        self.fillHoles = fillHoles
    }
}

/// What a repair changed.
public struct RepairReport: Codable, Sendable, Hashable {
    public var weldedVertices = 0
    public var removedFaces = 0
    public var removedComponents = 0
    public var flippedFaces = 0
    public var filledHoles = 0
    public var addedFaces = 0
    public var health = MeshHealth(boundaryEdges: 0, nonManifoldEdges: 0, misorientedEdges: 0, components: 0)

    public init() {}
}

extension Mesh {
    /// Welds, cleans, orients outward and closes the mesh. The result is watertight when the
    /// holes are simple loops, which is what Object Capture leaves.
    public func repaired(_ options: RepairOptions = RepairOptions()) -> (mesh: Mesh, report: RepairReport) {
        var report = RepairReport()
        var mesh = self
        let before = mesh.positions.count
        mesh = mesh.welded(tolerance: options.weldTolerance)
        report.weldedVertices = before - mesh.positions.count

        let faceCount = mesh.faces.count
        mesh = mesh.withoutDegenerateAndDuplicateFaces().withoutExtraFacesOnEdges()
        report.removedFaces = faceCount - mesh.faces.count

        if options.minimumComponentShare > 0 {
            let (kept, dropped) = mesh.droppingSmallComponents(share: options.minimumComponentShare)
            mesh = kept
            report.removedComponents = dropped
        }

        let (oriented, flipped) = mesh.orientedConsistently()
        mesh = oriented
        report.flippedFaces = flipped

        if options.fillHoles {
            let (filled, holes, added) = mesh.holesFilled()
            mesh = filled
            report.filledHoles = holes
            report.addedFaces = added
        }

        mesh = mesh.orientedOutward().compacted()
        report.health = mesh.health
        return (mesh, report)
    }

    /// Merges vertices within `tolerance` of each other (a grid hash; neighbours in the 27
    /// surrounding cells are checked so points either side of a cell wall still merge).
    public func welded(tolerance: Double) -> Mesh {
        guard tolerance > 0, !positions.isEmpty else { return self }
        struct Cell: Hashable { let x: Int, y: Int, z: Int }
        func cell(_ p: Vec3) -> Cell {
            Cell(x: Int((p.x / tolerance).rounded(.down)), y: Int((p.y / tolerance).rounded(.down)), z: Int((p.z / tolerance).rounded(.down)))
        }
        var grid: [Cell: [Int]] = [:]
        grid.reserveCapacity(positions.count)
        var remap = [Int](repeating: 0, count: positions.count)
        var kept: [Vec3] = []
        kept.reserveCapacity(positions.count)
        let t2 = tolerance * tolerance
        for (i, p) in positions.enumerated() {
            let c = cell(p)
            var match: Int?
            search: for dx in -1...1 {
                for dy in -1...1 {
                    for dz in -1...1 {
                        for k in grid[Cell(x: c.x + dx, y: c.y + dy, z: c.z + dz)] ?? [] {
                            let d = kept[k] - p
                            if dot(d, d) <= t2 {
                                match = k
                                break search
                            }
                        }
                    }
                }
            }
            if let match {
                remap[i] = match
            } else {
                remap[i] = kept.count
                grid[c, default: []].append(kept.count)
                kept.append(p)
            }
        }
        return Mesh(positions: kept, faces: faces.map { Face(remap[$0.a], remap[$0.b], remap[$0.c]) })
    }

    /// Drops faces with a repeated corner or no area, and second copies of a face.
    func withoutDegenerateAndDuplicateFaces() -> Mesh {
        var seen = Set<[Int]>()
        var kept: [Face] = []
        kept.reserveCapacity(faces.count)
        for f in faces where !f.isDegenerate {
            guard length(areaVector(f)) > 0 else { continue }
            let key = f.indices.sorted()
            if seen.insert(key).inserted { kept.append(f) }
        }
        return Mesh(positions: positions, faces: kept)
    }

    /// Keeps at most two faces on any edge (the first two met), so the surface is manifold.
    func withoutExtraFacesOnEdges() -> Mesh {
        var count: [EdgeKey: Int] = [:]
        var kept: [Face] = []
        kept.reserveCapacity(faces.count)
        for f in faces {
            let keys = f.edges.map { EdgeKey($0.0, $0.1) }
            if keys.contains(where: { (count[$0] ?? 0) >= 2 }) { continue }
            for k in keys { count[k, default: 0] += 1 }
            kept.append(f)
        }
        return Mesh(positions: positions, faces: kept)
    }

    func droppingSmallComponents(share: Double) -> (Mesh, Int) {
        let groups = components()
        guard let largest = groups.map(\.count).max(), groups.count > 1 else { return (self, 0) }
        let minimum = Int((Double(largest) * share).rounded(.up))
        let keep = groups.filter { $0.count >= minimum }
        let kept = keep.flatMap { $0 }.sorted().map { faces[$0] }
        return (Mesh(positions: positions, faces: kept), groups.count - keep.count)
    }

    /// Flips faces so neighbours agree: across every shared edge the two faces run opposite
    /// ways. Walks each piece from its first face.
    func orientedConsistently() -> (Mesh, Int) {
        var faces = self.faces
        let edges = edgeFaces()
        var visited = [Bool](repeating: false, count: faces.count)
        var flipped = 0
        for start in faces.indices where !visited[start] {
            visited[start] = true
            var stack = [start]
            while let f = stack.popLast() {
                for (u, v) in faces[f].edges {
                    for g in edges[EdgeKey(u, v)] ?? [] where g != f && !visited[g] {
                        visited[g] = true
                        // g must contain v→u; if it contains u→v it's the wrong way round.
                        if faces[g].edges.contains(where: { $0 == (u, v) }) {
                            faces[g] = faces[g].flipped
                            flipped += 1
                        }
                        stack.append(g)
                    }
                }
            }
        }
        return (Mesh(positions: positions, faces: faces), flipped)
    }

    /// Turns each piece inside out if its volume is negative, so normals point outward.
    func orientedOutward() -> Mesh {
        var faces = self.faces
        for group in components() {
            var v = 0.0
            for i in group {
                let (p, q, r) = corners(faces[i])
                v += dot(p, cross(q, r))
            }
            if v < 0 { for i in group { faces[i] = faces[i].flipped } }
        }
        return Mesh(positions: positions, faces: faces)
    }

    /// Closes every boundary loop: ear clipping in the loop's own best-fit plane when that
    /// projection is a simple polygon, otherwise a fan from a new center vertex.
    func holesFilled() -> (Mesh, Int, Int) {
        var mesh = self
        var holes = 0
        var added = 0
        for loop in boundaryLoops() {
            let points = loop.map { mesh.positions[$0] }
            var newFaces: [Face] = []
            if loop.count == 3 {
                newFaces = [Face(loop[0], loop[1], loop[2])]
            } else {
                let n = Triangulation.newellNormal(points)
                let (u, v) = Triangulation.basis(normal: n)
                let flat = points.map { SIMD2(dot($0, u), dot($0, v)) }
                if n != .zero, Triangulation.signedArea(flat) > 0, Self.isSimple(flat) {
                    let outline = zip(loop, flat).map { (id: $0, p: $1) }
                    newFaces = Triangulation.earClip(outline).map { Face($0.0, $0.1, $0.2) }
                } else {
                    let center = points.reduce(Vec3.zero, +) / Double(points.count)
                    let c = mesh.positions.count
                    mesh.positions.append(center)
                    for i in loop.indices { newFaces.append(Face(loop[i], loop[(i + 1) % loop.count], c)) }
                }
            }
            mesh.faces.append(contentsOf: newFaces)
            holes += 1
            added += newFaces.count
        }
        return (mesh, holes, added)
    }

    /// Whether no two non-adjacent edges of the polygon cross. Quadratic; for big loops it
    /// samples nothing and just says no, which sends them to the fan.
    static func isSimple(_ poly: [SIMD2<Double>]) -> Bool {
        let n = poly.count
        guard n <= 2_000 else { return false }
        func crosses(_ a: SIMD2<Double>, _ b: SIMD2<Double>, _ c: SIMD2<Double>, _ d: SIMD2<Double>) -> Bool {
            let d1 = Triangulation.cross2(c, d, a), d2 = Triangulation.cross2(c, d, b)
            let d3 = Triangulation.cross2(a, b, c), d4 = Triangulation.cross2(a, b, d)
            return ((d1 > 0 && d2 < 0) || (d1 < 0 && d2 > 0)) && ((d3 > 0 && d4 < 0) || (d3 < 0 && d4 > 0))
        }
        for i in 0..<n {
            for j in (i + 2)..<max(i + 2, n) where !(i == 0 && j == n - 1) {
                if crosses(poly[i], poly[(i + 1) % n], poly[j], poly[(j + 1) % n]) { return false }
            }
        }
        return true
    }
}
