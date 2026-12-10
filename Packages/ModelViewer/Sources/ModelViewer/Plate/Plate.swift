// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import simd

/// The printer's bed and build volume. Origin at the bed's front-left corner, +X right,
/// +Y toward the back, +Z up, millimeters: the printer's own coordinates (D-15).
public struct MachineDefinition: Sendable, Hashable, Codable {
    public var name: String
    /// Bed width (X) and depth (Y), mm.
    public var bedSize: SIMD2<Double>
    /// Printable height (Z), mm.
    public var maxHeight: Double

    public init(name: String, bedSize: SIMD2<Double>, maxHeight: Double) {
        self.name = name
        self.bedSize = bedSize
        self.maxHeight = maxHeight
    }

    /// Creality Ender 3 Pro: 235 × 235 × 250 mm (Alex's printer; Orca's profile uses the same).
    public static let ender3Pro = MachineDefinition(name: "Ender 3 Pro", bedSize: [235, 235], maxHeight: 250)

    public var volume: Box3 { Box3(min: .zero, max: [bedSize.x, bedSize.y, maxHeight]) }
    public var bedCenter: SIMD3<Double> { [bedSize.x / 2, bedSize.y / 2, 0] }
}

/// Where an object sits: rotated and scaled about its own center, then moved to `position`.
public struct ObjectTransform: Sendable, Hashable {
    /// The center of the mesh's own bounds, in plate coordinates (mm).
    public var position: SIMD3<Double>
    public var rotation: simd_quatd
    public var scale: SIMD3<Double>

    public init(position: SIMD3<Double> = .zero, rotation: simd_quatd = simd_quatd(ix: 0, iy: 0, iz: 0, r: 1),
                scale: SIMD3<Double> = [1, 1, 1]) {
        self.position = position
        self.rotation = rotation
        self.scale = scale
    }

    public static let identity = ObjectTransform()

    /// Rotation and scale only (no translation).
    public var linear: simd_double3x3 {
        simd_double3x3(rotation) * simd_double3x3(diagonal: scale)
    }

    public var matrix: simd_double4x4 {
        let l = linear
        return simd_double4x4(columns: (
            SIMD4(l.columns.0, 0), SIMD4(l.columns.1, 0), SIMD4(l.columns.2, 0), SIMD4(position, 1)))
    }

    /// Rotation as Euler angles in degrees, applied X, then Y, then Z (extrinsic), the
    /// convention desktop slicers show in their numeric panels.
    public var eulerDegrees: SIMD3<Double> {
        get {
            let m = simd_double3x3(rotation)
            // m = Rz * Ry * Rx; columns are the rotated axes.
            let sy = -m.columns.0.z
            let y = asin(max(-1, min(1, sy)))
            let x: Double, z: Double
            if abs(sy) < 0.999_999 {
                x = atan2(m.columns.1.z, m.columns.2.z)
                z = atan2(m.columns.0.y, m.columns.0.x)
            } else {  // gimbal lock: fold Z into X
                x = atan2(-m.columns.2.y, m.columns.1.y)
                z = 0
            }
            return SIMD3(x, y, z) * 180 / .pi
        }
        set {
            let r = newValue * .pi / 180
            let qx = simd_quatd(angle: r.x, axis: [1, 0, 0])
            let qy = simd_quatd(angle: r.y, axis: [0, 1, 0])
            let qz = simd_quatd(angle: r.z, axis: [0, 0, 1])
            rotation = (qz * qy * qx).normalized
        }
    }
}

/// One model on the plate.
public struct PlateObject: Identifiable, Sendable {
    public let id: UUID
    public var name: String
    public var mesh: TriangleMesh
    public var transform: ObjectTransform

    public init(id: UUID = UUID(), name: String, mesh: TriangleMesh, transform: ObjectTransform = .identity) {
        self.id = id
        self.name = name
        self.mesh = mesh
        self.transform = transform
    }

    /// Exact bounds in plate coordinates (every vertex transformed).
    public var worldBounds: Box3 { Self.bounds(of: mesh, linear: transform.linear, position: transform.position) }

    /// Volume as placed, mm³.
    public var volume: Double { mesh.volume * abs(simd_determinant(transform.linear)) }

    /// The size of the object as placed: its world bounds' size.
    public var size: SIMD3<Double> { worldBounds.size }

    static func bounds(of mesh: TriangleMesh, linear l: simd_double3x3, position: SIMD3<Double>) -> Box3 {
        // Float math for speed on large meshes; the error (< 1 µm at bed scale) is far below a layer.
        let lf = simd_float3x3(SIMD3<Float>(l.columns.0), SIMD3<Float>(l.columns.1), SIMD3<Float>(l.columns.2))
        var lo = SIMD3<Float>(repeating: .infinity), hi = SIMD3<Float>(repeating: -.infinity)
        for p in mesh.positions {
            let q = lf * p
            lo = simd_min(lo, q)
            hi = simd_max(hi, q)
        }
        guard lo.x <= hi.x else { return .empty }
        return Box3(min: SIMD3<Double>(lo) + position, max: SIMD3<Double>(hi) + position)
    }
}

/// Whether an object fits the build volume.
public enum Fit: Sendable, Hashable {
    case fits
    /// Some of it is outside: which sides (−X, +X, −Y, +Y, top). Below the bed can't happen:
    /// objects always rest on the bed.
    case outside(Set<Side>)

    public enum Side: String, Sendable, Hashable, CaseIterable { case left, right, front, back, top }

    public var fits: Bool { self == .fits }
}

/// The plate: a machine and the objects on it. A value type, so a snapshot is an undo step.
public struct Plate: Sendable {
    public var machine: MachineDefinition
    public var objects: [PlateObject]

    public init(machine: MachineDefinition = .ender3Pro, objects: [PlateObject] = []) {
        self.machine = machine
        self.objects = objects
    }

    public subscript(id: UUID) -> PlateObject? {
        get { objects.first { $0.id == id } }
        set {
            guard let i = objects.firstIndex(where: { $0.id == id }) else { return }
            if let newValue { objects[i] = newValue } else { objects.remove(at: i) }
        }
    }

    /// Tolerance for fit checks: a model exported at exactly the bed size still fits.
    public static let fitTolerance = 0.01

    public func fit(of object: PlateObject) -> Fit {
        Self.fit(object.worldBounds, in: machine.volume)
    }

    static func fit(_ b: Box3, in v: Box3) -> Fit {
        var sides = Set<Fit.Side>()
        let t = fitTolerance
        if b.min.x < v.min.x - t { sides.insert(.left) }
        if b.max.x > v.max.x + t { sides.insert(.right) }
        if b.min.y < v.min.y - t { sides.insert(.front) }
        if b.max.y > v.max.y + t { sides.insert(.back) }
        if b.max.z > v.max.z + t { sides.insert(.top) }
        return sides.isEmpty ? .fits : .outside(sides)
    }

    /// Whether everything on the plate fits (what Slice needs).
    public var allFit: Bool { objects.allSatisfy { fit(of: $0).fits } }
}
