// SPDX-License-Identifier: MPL-2.0
import Foundation

/// A symmetric 4×4 error quadric (Garland and Heckbert 1997): the sum of squared distances
/// to a set of planes.
struct Quadric {
    var a11 = 0.0, a12 = 0.0, a13 = 0.0, a14 = 0.0
    var a22 = 0.0, a23 = 0.0, a24 = 0.0
    var a33 = 0.0, a34 = 0.0
    var a44 = 0.0

    init() {}

    /// The plane n·p + d = 0, weighted.
    init(normal n: Vec3, d: Double, weight w: Double) {
        a11 = w * n.x * n.x; a12 = w * n.x * n.y; a13 = w * n.x * n.z; a14 = w * n.x * d
        a22 = w * n.y * n.y; a23 = w * n.y * n.z; a24 = w * n.y * d
        a33 = w * n.z * n.z; a34 = w * n.z * d
        a44 = w * d * d
    }

    static func + (l: Quadric, r: Quadric) -> Quadric {
        var q = Quadric()
        q.a11 = l.a11 + r.a11; q.a12 = l.a12 + r.a12; q.a13 = l.a13 + r.a13; q.a14 = l.a14 + r.a14
        q.a22 = l.a22 + r.a22; q.a23 = l.a23 + r.a23; q.a24 = l.a24 + r.a24
        q.a33 = l.a33 + r.a33; q.a34 = l.a34 + r.a34
        q.a44 = l.a44 + r.a44
        return q
    }

    func error(_ p: Vec3) -> Double {
        let x = p.x, y = p.y, z = p.z
        return a11 * x * x + 2 * a12 * x * y + 2 * a13 * x * z + 2 * a14 * x
            + a22 * y * y + 2 * a23 * y * z + 2 * a24 * y
            + a33 * z * z + 2 * a34 * z + a44
    }

    /// The point of least error, if the quadric pins one down.
    func minimizer() -> Vec3? {
        // Solve A p = −b by Cramer's rule.
        let det = a11 * (a22 * a33 - a23 * a23) - a12 * (a12 * a33 - a23 * a13) + a13 * (a12 * a23 - a22 * a13)
        guard abs(det) > 1e-12 else { return nil }
        let b1 = -a14, b2 = -a24, b3 = -a34
        let x = (b1 * (a22 * a33 - a23 * a23) - a12 * (b2 * a33 - a23 * b3) + a13 * (b2 * a23 - a22 * b3)) / det
        let y = (a11 * (b2 * a33 - a23 * b3) - b1 * (a12 * a33 - a23 * a13) + a13 * (a12 * b3 - b2 * a13)) / det
        let z = (a11 * (a22 * b3 - b2 * a23) - a12 * (a12 * b3 - b2 * a13) + b1 * (a12 * a23 - a22 * a13)) / det
        let p = Vec3(x, y, z)
        return p.x.isFinite && p.y.isFinite && p.z.isFinite ? p : nil
    }
}

/// A binary min-heap.
struct MinHeap<Element> {
    private var items: [Element] = []
    private let less: (Element, Element) -> Bool

    init(less: @escaping (Element, Element) -> Bool) { self.less = less }

    var isEmpty: Bool { items.isEmpty }

    mutating func push(_ e: Element) {
        items.append(e)
        var i = items.count - 1
        while i > 0 {
            let parent = (i - 1) / 2
            guard less(items[i], items[parent]) else { break }
            items.swapAt(i, parent)
            i = parent
        }
    }

    mutating func pop() -> Element? {
        guard !items.isEmpty else { return nil }
        items.swapAt(0, items.count - 1)
        let top = items.removeLast()
        var i = 0
        while true {
            let l = 2 * i + 1, r = l + 1
            var m = i
            if l < items.count && less(items[l], items[m]) { m = l }
            if r < items.count && less(items[r], items[m]) { m = r }
            if m == i { break }
            items.swapAt(i, m)
            i = m
        }
        return top
    }
}

extension Mesh {
    /// Fewer triangles with the shape kept: quadric-error edge collapses, cheapest first,
    /// until `targetTriangles` remain or no collapse is safe. A collapse is refused when it
    /// would pinch the surface (the edge's ends share neighbours other than across their
    /// faces) or turn a face over, so a watertight mesh stays watertight. Open rims are held
    /// in place by extra planes along them.
    public func decimated(to targetTriangles: Int) -> Mesh {
        guard targetTriangles >= 4, faces.count > targetTriangles else { return self }
        var positions = self.positions
        var faces = self.faces
        var faceAlive = [Bool](repeating: true, count: faces.count)
        var vertexAlive = [Bool](repeating: true, count: positions.count)
        var version = [Int](repeating: 0, count: positions.count)
        var vertexFaces = [[Int]](repeating: [], count: positions.count)
        var quadrics = [Quadric](repeating: Quadric(), count: positions.count)

        for (i, f) in faces.enumerated() {
            let av = areaVector(f)
            let area = length(av)
            guard area > 0 else { continue }
            let n = av / area
            let q = Quadric(normal: n, d: -dot(n, positions[f.a]), weight: area / 2)
            for v in f.indices {
                quadrics[v] = quadrics[v] + q
                vertexFaces[v].append(i)
            }
        }
        // Rims: a steep plane through each open edge, perpendicular to its face.
        let edgeMap = edgeFaces()
        for (key, list) in edgeMap where list.count == 1 {
            let f = faces[list[0]]
            let p = positions[key.lo], q = positions[key.hi]
            let n = normalized(cross(q - p, normal(of: f)))
            guard n != .zero else { continue }
            let c = Quadric(normal: n, d: -dot(n, p), weight: 1_000 * dot(q - p, q - p))
            quadrics[key.lo] = quadrics[key.lo] + c
            quadrics[key.hi] = quadrics[key.hi] + c
        }

        struct Candidate {
            var cost: Double
            var u: Int, v: Int
            var versionU: Int, versionV: Int
            var position: Vec3
        }
        // Ties break on the vertex numbers, so the same mesh always decimates the same way and a
        // recipe replays exactly.
        var heap = MinHeap<Candidate> { a, b in
            a.cost != b.cost ? a.cost < b.cost : (a.u, a.v) < (b.u, b.v)
        }

        func candidate(_ u: Int, _ v: Int) -> Candidate {
            let q = quadrics[u] + quadrics[v]
            let mid = (positions[u] + positions[v]) / 2
            var best = mid
            var bestCost = q.error(mid)
            var options = [positions[u], positions[v]]
            if let p = q.minimizer(), length(p - mid) < 4 * length(positions[u] - positions[v]) + 1e-9 { options.append(p) }
            for p in options {
                let c = q.error(p)
                if c < bestCost {
                    bestCost = c
                    best = p
                }
            }
            return Candidate(cost: Swift.max(0, bestCost), u: u, v: v, versionU: version[u], versionV: version[v], position: best)
        }

        func liveFaces(_ v: Int) -> [Int] { vertexFaces[v].filter { faceAlive[$0] } }
        func neighbours(_ v: Int) -> Set<Int> {
            var s = Set<Int>()
            for f in liveFaces(v) { for w in faces[f].indices where w != v { s.insert(w) } }
            return s
        }

        for key in edgeMap.keys.sorted(by: { ($0.lo, $0.hi) < ($1.lo, $1.hi) }) { heap.push(candidate(key.lo, key.hi)) }

        var aliveCount = faces.count
        while aliveCount > targetTriangles, let c = heap.pop() {
            let u = c.u, v = c.v
            guard vertexAlive[u], vertexAlive[v], version[u] == c.versionU, version[v] == c.versionV else { continue }
            let facesU = liveFaces(u), facesV = liveFaces(v)
            let shared = facesU.filter { faces[$0].indices.contains(v) }
            guard !shared.isEmpty else { continue }
            // Link condition: the only common neighbours are the far corners of shared faces.
            let common = neighbours(u).intersection(neighbours(v))
            guard common.count == shared.count else { continue }
            // No face may flip or collapse to a sliver.
            var safe = true
            for f in Set(facesU + facesV).sorted() where !shared.contains(f) {
                let before = faces[f]
                var after = before
                if after.a == u || after.a == v { after.a = -1 }
                if after.b == u || after.b == v { after.b = -1 }
                if after.c == u || after.c == v { after.c = -1 }
                let p0 = after.a < 0 ? c.position : positions[after.a]
                let p1 = after.b < 0 ? c.position : positions[after.b]
                let p2 = after.c < 0 ? c.position : positions[after.c]
                let nAfter = cross(p1 - p0, p2 - p0)
                let nBefore = areaVector(before, positions)
                if dot(nAfter, nBefore) <= 0.2 * length(nAfter) * length(nBefore) || length(nAfter) < 1e-12 {
                    safe = false
                    break
                }
            }
            guard safe else { continue }

            positions[u] = c.position
            for f in shared {
                faceAlive[f] = false
                aliveCount -= 1
            }
            for f in facesV where faceAlive[f] {
                var face = faces[f]
                if face.a == v { face.a = u }
                if face.b == v { face.b = u }
                if face.c == v { face.c = u }
                faces[f] = face
                vertexFaces[u].append(f)
            }
            vertexAlive[v] = false
            vertexFaces[v] = []
            vertexFaces[u] = liveFaces(u)
            quadrics[u] = quadrics[u] + quadrics[v]
            version[u] += 1
            version[v] += 1
            for w in neighbours(u).sorted() { heap.push(candidate(Swift.min(u, w), Swift.max(u, w))) }
        }

        let kept = faces.indices.filter { faceAlive[$0] }.map { faces[$0] }
        return Mesh(positions: positions, faces: kept).compacted()
    }

    @inline(__always) private func areaVector(_ f: Face, _ positions: [Vec3]) -> Vec3 {
        let p = positions[f.a], q = positions[f.b], r = positions[f.c]
        return cross(q - p, r - p)
    }
}
