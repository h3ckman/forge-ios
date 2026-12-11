// SPDX-License-Identifier: MPL-2.0
import Foundation

/// Polygon triangulation by ear clipping, with holes joined to their outline by bridges.
/// Quadratic, which is fine for the caps and holes of a scan (hundreds to a few thousand
/// corners); decimation runs before the base cut on big meshes so caps stay small.
enum Triangulation {
    typealias P = SIMD2<Double>

    @inline(__always) static func cross2(_ o: P, _ a: P, _ b: P) -> Double {
        (a.x - o.x) * (b.y - o.y) - (a.y - o.y) * (b.x - o.x)
    }

    /// Twice the signed area; positive when counter-clockwise.
    static func signedArea(_ poly: [P]) -> Double {
        var s = 0.0
        for i in poly.indices {
            let a = poly[i], b = poly[(i + 1) % poly.count]
            s += a.x * b.y - b.x * a.y
        }
        return s
    }

    static func contains(_ poly: [P], _ p: P) -> Bool {
        var inside = false
        var j = poly.count - 1
        for i in poly.indices {
            let a = poly[i], b = poly[j]
            if (a.y > p.y) != (b.y > p.y), p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x {
                inside.toggle()
            }
            j = i
        }
        return inside
    }

    /// An orthonormal basis (u, v) of the plane with normal `n`, so (u, v, n) is right-handed.
    static func basis(normal n: Vec3) -> (Vec3, Vec3) {
        let helper: Vec3 = abs(n.x) < 0.9 ? Vec3(1, 0, 0) : Vec3(0, 1, 0)
        let u = normalized(cross(helper, n))
        let v = cross(n, u)
        return (u, v)
    }

    /// Newell's normal of a loop of points: robust for non-planar loops.
    static func newellNormal(_ points: [Vec3]) -> Vec3 {
        var n = Vec3.zero
        for i in points.indices {
            let a = points[i], b = points[(i + 1) % points.count]
            n.x += (a.y - b.y) * (a.z + b.z)
            n.y += (a.z - b.z) * (a.x + b.x)
            n.z += (a.x - b.x) * (a.y + b.y)
        }
        return normalized(n)
    }

    /// Triangles over `outline` (counter-clockwise) minus `holes` (clockwise), as indices
    /// into the caller's vertex ids. Each triangle winds counter-clockwise.
    static func triangulate(outline: [(id: Int, p: P)], holes: [[(id: Int, p: P)]]) -> [(Int, Int, Int)] {
        var polygon = outline
        // Join holes from the one reaching furthest right, as the bridge search expects.
        let ordered = holes.filter { $0.count >= 3 }.sorted { a, b in
            (a.map(\.p.x).max() ?? 0) > (b.map(\.p.x).max() ?? 0)
        }
        for hole in ordered { polygon = bridge(polygon, hole) }
        return earClip(polygon)
    }

    /// Joins a hole into the polygon with a two-way cut from the hole's rightmost corner to a
    /// corner of the polygon it can see.
    static func bridge(_ polygon: [(id: Int, p: P)], _ hole: [(id: Int, p: P)]) -> [(id: Int, p: P)] {
        guard let mIndex = hole.indices.max(by: { hole[$0].p.x < hole[$1].p.x }) else { return polygon }
        let m = hole[mIndex].p
        // Closest crossing of the ray from m towards +x.
        var best: (x: Double, index: Int)?
        for i in polygon.indices {
            let a = polygon[i].p, b = polygon[(i + 1) % polygon.count].p
            guard (a.y - m.y) * (b.y - m.y) <= 0, a.y != b.y else { continue }
            let x = a.x + (m.y - a.y) / (b.y - a.y) * (b.x - a.x)
            guard x >= m.x else { continue }
            let candidate = a.x > b.x ? i : (i + 1) % polygon.count
            if best == nil || x < best!.x { best = (x, candidate) }
        }
        var target = best?.index ?? polygon.indices.min(by: { length2(polygon[$0].p - m) < length2(polygon[$1].p - m) })!
        if let best {
            // A reflex corner inside the triangle (m, crossing, candidate) would block the
            // view; take the one closest in angle to the ray.
            let i = P(best.x, m.y), p = polygon[target].p
            var bestAngle = Double.infinity
            for (k, corner) in polygon.enumerated() where k != target {
                let q = corner.p
                guard pointInTriangle(q, m, i, p) || pointInTriangle(q, m, p, i) else { continue }
                let prev = polygon[(k + polygon.count - 1) % polygon.count].p
                let next = polygon[(k + 1) % polygon.count].p
                guard cross2(prev, q, next) < 0 else { continue }
                let angle = abs(atan2(q.y - m.y, q.x - m.x))
                if angle < bestAngle {
                    bestAngle = angle
                    target = k
                }
            }
        }
        var result: [(id: Int, p: P)] = []
        result.reserveCapacity(polygon.count + hole.count + 2)
        result.append(contentsOf: polygon[...target])
        for k in 0...hole.count { result.append(hole[(mIndex + k) % hole.count]) }
        result.append(polygon[target])
        if target + 1 < polygon.count { result.append(contentsOf: polygon[(target + 1)...]) }
        return result
    }

    @inline(__always) static func length2(_ p: P) -> Double { p.x * p.x + p.y * p.y }

    static func pointInTriangle(_ p: P, _ a: P, _ b: P, _ c: P) -> Bool {
        cross2(a, b, p) >= 0 && cross2(b, c, p) >= 0 && cross2(c, a, p) >= 0
    }

    /// Ear clipping of a simple (or bridged) counter-clockwise polygon. When no clean ear is
    /// left (nearly collinear or touching corners) it cuts the flattest corner, so it always
    /// finishes.
    static func earClip(_ polygon: [(id: Int, p: P)]) -> [(Int, Int, Int)] {
        var ring = Array(polygon.indices)
        var triangles: [(Int, Int, Int)] = []
        triangles.reserveCapacity(max(0, polygon.count - 2))
        var i = 0
        var stalled = 0
        while ring.count > 3 {
            let n = ring.count
            let ia = ring[(i + n - 1) % n], ib = ring[i % n], ic = ring[(i + 1) % n]
            let a = polygon[ia].p, b = polygon[ib].p, c = polygon[ic].p
            var isEar = cross2(a, b, c) > 0
            if isEar {
                for k in ring where k != ia && k != ib && k != ic {
                    let q = polygon[k].p
                    if q == a || q == b || q == c { continue }
                    if pointInTriangle(q, a, b, c) {
                        isEar = false
                        break
                    }
                }
            }
            if isEar || stalled >= n {
                if !isEar {
                    // No ear anywhere: cut the corner closest to straight.
                    let k = (0..<n).min { x, y in
                        abs(cross2(polygon[ring[(x + n - 1) % n]].p, polygon[ring[x]].p, polygon[ring[(x + 1) % n]].p))
                            < abs(cross2(polygon[ring[(y + n - 1) % n]].p, polygon[ring[y]].p, polygon[ring[(y + 1) % n]].p))
                    }!
                    i = k
                    let pa = ring[(k + n - 1) % n], pb = ring[k], pc = ring[(k + 1) % n]
                    triangles.append((polygon[pa].id, polygon[pb].id, polygon[pc].id))
                } else {
                    triangles.append((polygon[ia].id, polygon[ib].id, polygon[ic].id))
                }
                ring.remove(at: i % n)
                i = max(0, (i % n) - 1)
                stalled = 0
            } else {
                i = (i + 1) % n
                stalled += 1
            }
        }
        if ring.count == 3 {
            triangles.append((polygon[ring[0]].id, polygon[ring[1]].id, polygon[ring[2]].id))
        }
        return triangles.filter { $0.0 != $0.1 && $0.1 != $0.2 && $0.0 != $0.2 }
    }
}
