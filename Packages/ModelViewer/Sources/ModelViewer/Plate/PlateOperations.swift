// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import simd

/// The plate edits from the Prepare toolbar and inspector. Every edit leaves objects resting
/// on the bed (like OrcaSlicer: no floating or sunk objects in v1).
extension Plate {
    /// Puts everything on another printer's bed. Each object keeps its place from the bed's middle,
    /// which is where a slicer measures from, so some may no longer fit.
    public mutating func move(to machine: MachineDefinition) {
        let shift = machine.bedCenter - self.machine.bedCenter
        self.machine = machine
        for i in objects.indices { objects[i].transform.position += shift }
    }

    /// Moves an object so its lowest point touches the bed.
    public mutating func dropToBed(_ id: UUID) {
        guard var o = self[id] else { return }
        let b = o.worldBounds
        guard !b.isEmpty else { return }
        o.transform.position.z -= b.min.z
        self[id] = o
    }

    /// Centers an object on the bed (X and Y), keeping it on the bed.
    public mutating func center(_ id: UUID) {
        guard var o = self[id] else { return }
        let b = o.worldBounds
        o.transform.position.x += machine.bedCenter.x - b.center.x
        o.transform.position.y += machine.bedCenter.y - b.center.y
        self[id] = o
        dropToBed(id)
    }

    /// Rotates an object so the face with outward normal `worldNormal` (as currently placed)
    /// faces down, then drops it onto the bed.
    public mutating func layFlat(_ id: UUID, worldNormal n: SIMD3<Double>) {
        guard var o = self[id], simd_length(n) > 1e-9 else { return }
        let q = Self.rotation(from: simd_normalize(n), to: [0, 0, -1])
        o.transform.rotation = (q * o.transform.rotation).normalized
        self[id] = o
        dropToBed(id)
    }

    /// Lays the object on its largest flat face that it can rest on (a face whose plane
    /// touches the object only from below). Returns the normal used, or nil if none was found.
    @discardableResult
    public mutating func autoLayFlat(_ id: UUID) -> SIMD3<Double>? {
        guard let o = self[id], let n = FlatFaces.best(of: o) else { return nil }
        layFlat(id, worldNormal: n)
        return n
    }

    /// Places an object on a free spot of the bed, as near the center as possible, keeping
    /// `spacing` mm from other objects. Falls back to the center (overlapping, and the fit
    /// check says so) when nothing is free.
    public mutating func placeOnFreeSpot(_ id: UUID, spacing: Double = 5) {
        guard var o = self[id] else { return }
        let others = objects.filter { $0.id != id }.map(\.worldBounds)
        let b0 = o.worldBounds
        let half = SIMD2(b0.size.x, b0.size.y) / 2
        let bed = machine.bedSize
        let step = 5.0
        let c = SIMD2(bed.x / 2, bed.y / 2)
        // Candidates on a grid, nearest the center first.
        var candidates: [SIMD2<Double>] = []
        var x = half.x
        while x <= bed.x - half.x + 1e-9 {
            var y = half.y
            while y <= bed.y - half.y + 1e-9 {
                candidates.append([x, y])
                y += step
            }
            x += step
        }
        candidates.append(c)  // exact center first among equals
        candidates.sort { simd_distance_squared($0, c) < simd_distance_squared($1, c) }
        let spot = candidates.first { p in
            let d = SIMD3(p.x - b0.center.x, p.y - b0.center.y, 0)
            let moved = b0.offset(by: d)
            let padded = Box3(min: moved.min - spacing, max: moved.max + spacing)
            return !others.contains { padded.footprintIntersects($0) }
        } ?? c
        o.transform.position.x += spot.x - b0.center.x
        o.transform.position.y += spot.y - b0.center.y
        self[id] = o
        dropToBed(id)
    }

    /// Adds an imported object. With a placement from the file (3MF) that fits the bed, it
    /// keeps it; otherwise it goes on a free spot.
    @discardableResult
    public mutating func add(_ imported: ImportedObject) -> UUID {
        let object = PlateObject(name: imported.name, mesh: imported.mesh,
                                 transform: ObjectTransform(position: imported.placement ?? .zero))
        objects.append(object)
        dropToBed(object.id)
        let placed = self[object.id]!
        let keepsPlacement = imported.placement != nil && fit(of: placed).fits
            && !objects.contains { $0.id != object.id && $0.worldBounds.footprintIntersects(placed.worldBounds) }
        if !keepsPlacement { placeOnFreeSpot(object.id) }
        return object.id
    }

    /// A copy of an object beside it.
    @discardableResult
    public mutating func duplicate(_ id: UUID) -> UUID? {
        guard let o = self[id] else { return nil }
        let copy = PlateObject(name: o.name, mesh: o.mesh, transform: o.transform)
        objects.append(copy)
        placeOnFreeSpot(copy.id)
        return copy.id
    }

    /// Re-places every object, biggest footprint first.
    public mutating func arrange() {
        let order = objects.sorted { a, b in
            let sa = a.size, sb = b.size
            return sa.x * sa.y > sb.x * sb.y
        }.map(\.id)
        let all = objects
        objects = []
        for id in order {
            guard let o = all.first(where: { $0.id == id }) else { continue }
            objects.append(o)
            placeOnFreeSpot(id)
        }
        // Keep the list order people see in the navigator.
        objects.sort { a, b in all.firstIndex { $0.id == a.id }! < all.firstIndex { $0.id == b.id }! }
    }

    /// The shortest rotation taking unit vector `a` to unit vector `b`, including opposite vectors.
    static func rotation(from a: SIMD3<Double>, to b: SIMD3<Double>) -> simd_quatd {
        let d = simd_dot(a, b)
        if d > 1 - 1e-12 { return simd_quatd(ix: 0, iy: 0, iz: 0, r: 1) }
        if d < -1 + 1e-12 {
            // Half a turn about any axis perpendicular to a.
            var axis = simd_cross(a, [1, 0, 0])
            if simd_length(axis) < 1e-6 { axis = simd_cross(a, [0, 1, 0]) }
            return simd_quatd(angle: .pi, axis: simd_normalize(axis))
        }
        return simd_quatd(from: a, to: b)
    }
}

/// Flat faces an object can rest on, found by grouping triangles by normal.
enum FlatFaces {
    struct Candidate { var normal: SIMD3<Double>; var area: Double }

    /// Faces of the object as placed, largest first, that are supporting planes: no vertex
    /// lies beyond them (within `tolerance` mm), so the object can rest on them.
    static func candidates(of object: PlateObject, tolerance: Double = 0.05, limit: Int = 24) -> [Candidate] {
        let l = object.transform.linear
        let mesh = object.mesh
        guard !mesh.isEmpty else { return [] }
        let lf = simd_float3x3(SIMD3<Float>(l.columns.0), SIMD3<Float>(l.columns.1), SIMD3<Float>(l.columns.2))
        let world = mesh.positions.map { lf * $0 }

        // Area per quantized normal (about 0.6° buckets) and an area-weighted mean normal and offset.
        struct Bucket { var area: Double = 0; var normal = SIMD3<Double>.zero; var offset = -Double.infinity }
        var buckets: [SIMD3<Int32>: Bucket] = [:]
        for t in 0..<mesh.triangleCount {
            let a = world[Int(mesh.indices[3 * t])], b = world[Int(mesh.indices[3 * t + 1])], c = world[Int(mesh.indices[3 * t + 2])]
            let cr = SIMD3<Double>(simd_cross(b - a, c - a))
            let twiceArea = simd_length(cr)
            guard twiceArea > 1e-9 else { continue }
            let n = cr / twiceArea
            let key = SIMD3<Int32>((n * 100).rounded(.toNearestOrAwayFromZero))
            let area = twiceArea / 2
            var bucket = buckets[key, default: Bucket()]
            bucket.area += area
            bucket.normal += n * area
            bucket.offset = max(bucket.offset, simd_dot(n, SIMD3<Double>(a)))
            buckets[key] = bucket
        }
        let top = buckets.values.sorted { $0.area > $1.area }.prefix(limit)
        var result: [Candidate] = []
        for bucket in top {
            let n = simd_normalize(bucket.normal)
            var support = -Double.infinity
            for p in world { support = max(support, simd_dot(n, SIMD3<Double>(p))) }
            // The bucket's plane must be the object's extreme plane in direction n.
            if support - bucket.offset <= tolerance + 1e-6 * abs(support) {
                result.append(Candidate(normal: n, area: bucket.area))
            }
        }
        return result
    }

    static func best(of object: PlateObject) -> SIMD3<Double>? {
        candidates(of: object).first?.normal
    }
}
