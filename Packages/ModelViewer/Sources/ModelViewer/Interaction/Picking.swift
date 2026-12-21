// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Sampo3D
import simd

/// What a tap or click hit on the plate.
public struct PlateHit: Sendable, Hashable {
    public var objectID: UUID
    public var triangle: Int
    /// The hit point, plate coordinates (mm).
    public var point: SIMD3<Double>
    /// The outward normal of the hit triangle as placed (unit length).
    public var normal: SIMD3<Double>
    public var distance: Double
}

extension Plate {
    /// The nearest object triangle along a ray. Our own ray cast (not RealityKit's) so the same
    /// answer comes back in tests, on any renderer, and with the exact triangle for lay flat.
    /// The ray comes from Sampo3D's camera in `Float`; it's cast in `Double`, as the plate's
    /// transforms are.
    public func hit(_ ray: ViewportRay) -> PlateHit? {
        let origin = SIMD3<Double>(ray.origin), direction = simd_normalize(SIMD3<Double>(ray.direction))
        var best: PlateHit?
        for object in objects {
            guard let h = Self.hit(origin: origin, direction: direction, object: object),
                  h.distance < (best?.distance ?? .infinity) else { continue }
            best = h
        }
        return best
    }

    static func hit(origin: SIMD3<Double>, direction: SIMD3<Double>, object: PlateObject) -> PlateHit? {
        let b = object.worldBounds
        guard rayHitsBox(origin: origin, direction: direction, b.min - 0.01, b.max + 0.01) else { return nil }
        // Into the object's own space, where the mesh lives.
        let m = object.transform.matrix
        let inv = m.inverse
        let o4 = inv * SIMD4(origin, 1)
        let d4 = inv * SIMD4(direction, 0)
        let o = SIMD3(o4.x, o4.y, o4.z), d = SIMD3(d4.x, d4.y, d4.z)
        let mesh = object.mesh
        var bestT = Double.infinity
        var bestTriangle = -1
        for t in 0..<mesh.triangleCount {
            let (a, b, c) = mesh.triangle(t)
            if let s = intersect(o, d, SIMD3<Double>(a), SIMD3<Double>(b), SIMD3<Double>(c)), s < bestT {
                bestT = s
                bestTriangle = t
            }
        }
        guard bestTriangle >= 0 else { return nil }
        let (a, bb, c) = mesh.triangle(bestTriangle)
        let local = simd_cross(SIMD3<Double>(bb - a), SIMD3<Double>(c - a))
        // Normals transform by the inverse transpose of the linear part.
        let normalMatrix = object.transform.linear.inverse.transpose
        var n = simd_normalize(normalMatrix * local)
        if simd_determinant(object.transform.linear) < 0 { n = -n }
        let pLocal = o + d * bestT
        let p4 = m * SIMD4(pLocal, 1)
        let p = SIMD3(p4.x, p4.y, p4.z)
        return PlateHit(objectID: object.id, triangle: bestTriangle, point: p, normal: n, distance: simd_distance(p, origin))
    }

    /// Möller–Trumbore; returns the ray parameter (in units of `d`), two-sided.
    @inline(__always)
    static func intersect(_ o: SIMD3<Double>, _ d: SIMD3<Double>, _ a: SIMD3<Double>, _ b: SIMD3<Double>, _ c: SIMD3<Double>) -> Double? {
        let e1 = b - a, e2 = c - a
        let p = simd_cross(d, e2)
        let det = simd_dot(e1, p)
        guard abs(det) > 1e-12 else { return nil }
        let inv = 1 / det
        let s = o - a
        let u = simd_dot(s, p) * inv
        guard u >= 0, u <= 1 else { return nil }
        let q = simd_cross(s, e1)
        let v = simd_dot(d, q) * inv
        guard v >= 0, u + v <= 1 else { return nil }
        let t = simd_dot(e2, q) * inv
        return t > 1e-9 ? t : nil
    }

    static func rayHitsBox(origin: SIMD3<Double>, direction: SIMD3<Double>, _ lo: SIMD3<Double>, _ hi: SIMD3<Double>) -> Bool {
        var tmin = -Double.infinity, tmax = Double.infinity
        for i in 0..<3 {
            let d = direction[i], o = origin[i]
            if abs(d) < 1e-12 {
                if o < lo[i] || o > hi[i] { return false }
            } else {
                var t1 = (lo[i] - o) / d, t2 = (hi[i] - o) / d
                if t1 > t2 { swap(&t1, &t2) }
                tmin = max(tmin, t1)
                tmax = min(tmax, t2)
                if tmin > tmax { return false }
            }
        }
        return tmax > 0
    }
}
