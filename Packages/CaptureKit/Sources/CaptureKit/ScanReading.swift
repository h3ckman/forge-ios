// SPDX-License-Identifier: MPL-2.0
import Foundation
import MeshKit
import ModelIO
import simd
#if canImport(USDKit)
import USDKit
#endif

/// Reads a reconstructed model (USDZ from Object Capture or the Mac helper) into a MeshKit
/// mesh in the file's own units, and says what those units are (forge D-15: convert at the
/// edges). Geometry comes through ModelIO, with every node's transform applied; the units
/// and up axis come from the USD stage through USDKit, so they're read, not assumed.
public enum ScanReading {
    public enum ReadError: Error, Equatable, LocalizedError {
        case unreadable
        case noTriangles

        public var errorDescription: String? {
            switch self {
            case .unreadable: "The model file couldn’t be read."
            case .noTriangles: "The model has no surface to print."
            }
        }
    }

    /// A model as read.
    public struct Model: Sendable {
        public var mesh: Mesh
        public var units: SourceUnits
        /// `false` when the file didn't say (or USDKit isn't available) and Object Capture's
        /// meters, Y up, were used.
        public var unitsStated: Bool
    }

    public static func read(_ url: URL) throws -> Model {
        let asset = MDLAsset(url: url)
        let meshes = (asset.childObjects(of: MDLMesh.self) as? [MDLMesh]) ?? []
        var positions: [Vec3] = []
        var faces: [Face] = []
        for mesh in meshes {
            let transform = MDLTransform.globalTransform(with: mesh, atTime: 0)
            let base = positions.count
            guard let attribute = mesh.vertexAttributeData(forAttributeNamed: MDLVertexAttributePosition, as: .float3) else { continue }
            for i in 0..<mesh.vertexCount {
                let p = attribute.dataStart.advanced(by: i * attribute.stride).assumingMemoryBound(to: Float.self)
                let world = transform * SIMD4<Float>(p[0], p[1], p[2], 1)
                positions.append(Vec3(Double(world.x), Double(world.y), Double(world.z)) / Double(world.w == 0 ? 1 : world.w))
            }
            for case let submesh as MDLSubmesh in mesh.submeshes ?? [] where submesh.geometryType == .triangles {
                let indices = Self.indices(of: submesh)
                for t in stride(from: 0, to: indices.count - 2, by: 3) {
                    faces.append(Face(base + indices[t], base + indices[t + 1], base + indices[t + 2]))
                }
            }
        }
        guard !faces.isEmpty else { throw meshes.isEmpty ? ReadError.unreadable : ReadError.noTriangles }
        let (units, stated) = Self.units(of: url)
        return Model(mesh: Mesh(positions: positions, faces: faces), units: units, unitsStated: stated)
    }

    static func indices(of submesh: MDLSubmesh) -> [Int] {
        let map = submesh.indexBuffer.map()
        let count = submesh.indexCount
        switch submesh.indexType {
        case .uInt8:
            let p = map.bytes.assumingMemoryBound(to: UInt8.self)
            return (0..<count).map { Int(p[$0]) }
        case .uInt16:
            let p = map.bytes.assumingMemoryBound(to: UInt16.self)
            return (0..<count).map { Int(p[$0]) }
        default:
            let p = map.bytes.assumingMemoryBound(to: UInt32.self)
            return (0..<count).map { Int(p[$0]) }
        }
    }

    /// The stage's `metersPerUnit` and `upAxis`. USD's own fallback is centimeters, Y up, when
    /// a stage authors neither; Object Capture authors both (meters, Y up).
    static func units(of url: URL) -> (SourceUnits, Bool) {
        #if canImport(USDKit)
        if #available(iOS 27, macOS 27, *), let stage = try? USDStage.open(url) {
            let axis: UpAxis = stage.upAxis.string.uppercased() == "Z" ? .z : .y
            let meters = stage.hasAuthoredMetersPerUnit ? stage.metersPerUnit : SourceUnits.usdFallback.metersPerUnit
            return (SourceUnits(metersPerUnit: meters, upAxis: axis), true)
        }
        #endif
        return (.objectCapture, false)
    }
}
