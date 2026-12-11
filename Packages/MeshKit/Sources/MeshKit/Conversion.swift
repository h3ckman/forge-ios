// SPDX-License-Identifier: MPL-2.0
import Foundation

/// The axis a source file calls up.
public enum UpAxis: String, Codable, Sendable, Hashable {
    case y = "Y"
    case z = "Z"
}

/// Where a mesh's numbers came from: the length of one unit in meters and the up axis, as
/// the file states them (USD's `metersPerUnit` and `upAxis`). Object Capture writes meters,
/// Y up; Forge works in millimeters, Z up (forge D-15).
public struct SourceUnits: Codable, Sendable, Hashable {
    public var metersPerUnit: Double
    public var upAxis: UpAxis

    public init(metersPerUnit: Double, upAxis: UpAxis) {
        self.metersPerUnit = metersPerUnit
        self.upAxis = upAxis
    }

    /// USD's own fallbacks when a stage doesn't say: centimeters, Y up.
    public static let usdFallback = SourceUnits(metersPerUnit: 0.01, upAxis: .y)
    /// What Object Capture and `PhotogrammetrySession` write.
    public static let objectCapture = SourceUnits(metersPerUnit: 1, upAxis: .y)

    /// Millimeters per source unit.
    public var millimetersPerUnit: Double { metersPerUnit * 1000 }

    /// A source point in print space: scaled to millimeters and, for Y-up sources, turned a
    /// quarter about X so the source's up (+Y) becomes +Z and its front (+Z) becomes −Y. The
    /// turn keeps the handedness, so faces stay outward.
    public func toPrintSpace(_ p: Vec3) -> Vec3 {
        let mm = p * millimetersPerUnit
        switch upAxis {
        case .z: return mm
        case .y: return Vec3(mm.x, -mm.z, mm.y)
        }
    }
}

extension Mesh {
    /// The mesh in millimeters, Z up.
    public func converted(from units: SourceUnits) -> Mesh {
        mapped(units.toPrintSpace)
    }

    /// Moved so its footprint is centered on the origin and it rests on Z = 0.
    public func centeredOnBed() -> Mesh {
        let b = bounds
        guard !b.isEmpty else { return self }
        let offset = Vec3(b.center.x, b.center.y, b.min.z)
        return mapped { $0 - offset }
    }
}
