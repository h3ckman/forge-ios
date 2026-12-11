// SPDX-License-Identifier: MPL-2.0
import Foundation

/// An extent of the mesh's bounding box, in print space.
public enum MeshAxis: String, Codable, Sendable, CaseIterable, Hashable {
    /// Width, left to right (X).
    case x
    /// Depth, front to back (Y).
    case y
    /// Height (Z).
    case z

    func component(_ v: Vec3) -> Double {
        switch self {
        case .x: v.x
        case .y: v.y
        case .z: v.z
        }
    }
}

extension Mesh {
    /// The mesh grown or shrunk by the same factor on every axis, about the center of its
    /// footprint at its base, so it stays where it stands.
    public func scaled(by factor: Double) -> Mesh {
        let b = bounds
        let anchor = b.isEmpty ? Vec3.zero : Vec3(b.center.x, b.center.y, b.min.z)
        return mapped { anchor + ($0 - anchor) * factor }
    }

    /// The uniform factor that makes the bounding box `targetMM` long along `axis`; `nil` if
    /// the mesh has no extent there or the target isn't positive.
    public func scaleFactor(toMatch targetMM: Double, along axis: MeshAxis) -> Double? {
        let current = axis.component(bounds.size)
        guard current > 0, targetMM > 0, targetMM.isFinite else { return nil }
        return targetMM / current
    }
}
