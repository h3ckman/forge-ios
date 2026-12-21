// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Sampo3DFormats
import simd

/// One object read from a model file.
public struct ImportedObject: Sendable {
    public var name: String
    /// Centered on its bounds; mm, Z-up.
    public var mesh: TriangleMesh
    /// Where the file placed the center of the object (3MF build items), in the file's
    /// coordinates; `nil` when the format has no placement (STL, OBJ): the plate arranges it.
    public var placement: SIMD3<Double>?

    public init(name: String, mesh: TriangleMesh, placement: SIMD3<Double>? = nil) {
        self.name = name
        self.mesh = mesh
        self.placement = placement
    }
}

/// One build item of a 3MF with its transform kept apart from its mesh.
public struct PlacedObject: Sendable {
    public var name: String
    /// In the object's own coordinates, millimeters, as the file stores it (not centered).
    public var mesh: TriangleMesh
    /// Where the build places it (column vectors: `transform * p`), millimeters.
    public var transform: simd_double4x4

    public init(name: String, mesh: TriangleMesh, transform: simd_double4x4) {
        self.name = name
        self.mesh = mesh
        self.transform = transform
    }
}

public enum MeshImportError: Error, Equatable, LocalizedError {
    case unsupportedFormat(String)
    case empty
    case malformed(String)
    /// More triangles than the read allows (`ViewportReadOptions.maximumTriangleCount`).
    case tooLarge(triangles: Int)

    public var errorDescription: String? {
        switch self {
        case .unsupportedFormat(let ext): "Thingforge can't open .\(ext) files yet. Try STL, 3MF, or OBJ."
        case .empty: "The file has no triangles."
        case .malformed(let why): "The file looks damaged: \(why)."
        case .tooLarge(let count): "The file has \(count) triangles, more than Thingforge opens."
        }
    }
}

/// Reads STL, OBJ and 3MF files into meshes in millimeters, Z-up, with Sampo3D's readers
/// (Sampo3DFormats, forge D-52). STL and OBJ have no units, so their numbers are millimeters,
/// as desktop slicers take them; a 3MF's `unit` is honored. Other formats Sampo3D reads stay
/// closed here: these three are the ones the app opens.
public enum MeshImport {
    public static let supportedExtensions = ["stl", "3mf", "obj"]

    public static func read(contentsOf url: URL, options: ViewportReadOptions = ViewportReadOptions()) throws -> [ImportedObject] {
        let mesh = try viewportMesh(fileExtension: url.pathExtension) { try ViewportMesh(contentsOf: url, options: options) }
        return try objects(in: mesh, name: url.deletingPathExtension().lastPathComponent)
    }

    public static func read(_ data: Data, fileExtension: String, name: String,
                            options: ViewportReadOptions = ViewportReadOptions()) throws -> [ImportedObject] {
        let mesh = try viewportMesh(fileExtension: fileExtension) { format in
            try ViewportMesh(data: data, format: format, options: options)
        }
        return try objects(in: mesh, name: name)
    }

    /// A 3MF's build items with their meshes in their own coordinates and their transforms
    /// apart, for reopening a plate Forge wrote exactly as it was; `read` applies the transforms.
    public static func placedObjects(in3MF data: Data, name: String) throws -> [PlacedObject] {
        let options = ViewportReadOptions(appliesBuildTransforms: false)
        let mesh = try viewportMesh(fileExtension: "3mf") { format in
            try ViewportMesh(data: data, format: format, options: options)
        }
        let items = mesh.placedItems
        return items.map { placed in
            PlacedObject(name: objectName(placed, count: items.count, fallback: name),
                         mesh: TriangleMesh.merged(placed.parts), transform: simd_double4x4(placed.item.transform))
        }.filter { !$0.mesh.isEmpty }
    }

    /// One object per 3MF build item, however many parts it's made of; STL and OBJ are one
    /// object, their groups merged.
    static func objects(in mesh: ViewportMesh, name: String) throws -> [ImportedObject] {
        let objects: [ImportedObject]
        if mesh.format == .threeMF {
            let items = mesh.placedItems
            // The mesh keeps its placement; it's centered below and records where it was.
            objects = items.map { placed in
                ImportedObject(name: objectName(placed, count: items.count, fallback: name),
                               mesh: TriangleMesh.merged(placed.parts), placement: .zero)
            }
        } else {
            objects = [ImportedObject(name: name, mesh: TriangleMesh.merged(mesh.parts), placement: nil)]
        }
        let nonEmpty = objects.filter { !$0.mesh.isEmpty }
        guard !nonEmpty.isEmpty else { throw MeshImportError.empty }
        return nonEmpty.map { object in
            let (centered, offset) = object.mesh.centered()
            return ImportedObject(name: object.name, mesh: centered, placement: object.placement.map { $0 + offset })
        }
    }

    /// The item's object name, else the file's name, numbered when the build has several items.
    private static func objectName(_ placed: ViewportMesh.PlacedItem, count: Int, fallback: String) -> String {
        if let name = placed.parts.lazy.compactMap(\.name).first(where: { !$0.isEmpty }) { return name }
        return count > 1 ? "\(fallback) \(placed.item.index + 1)" : fallback
    }

    /// Reads with Sampo3D after checking the extension is one the app opens, and says what
    /// went wrong in `MeshImportError`'s terms.
    static func viewportMesh(fileExtension: String, _ read: (ViewportFileFormat) throws -> ViewportMesh) throws -> ViewportMesh {
        let ext = fileExtension.lowercased()
        guard supportedExtensions.contains(ext), let format = ViewportFileFormat(pathExtension: ext) else {
            throw MeshImportError.unsupportedFormat(fileExtension)
        }
        do {
            return try read(format)
        } catch let error as ViewportFormatError {
            throw MeshImportError(error)
        }
    }

    static func viewportMesh(fileExtension: String, _ read: () throws -> ViewportMesh) throws -> ViewportMesh {
        try viewportMesh(fileExtension: fileExtension) { _ in try read() }
    }
}

extension MeshImportError {
    init(_ error: ViewportFormatError) {
        switch error {
        case .unsupportedFormat(let ext): self = .unsupportedFormat(ext)
        case .malformed(let why): self = .malformed(why)
        case .empty: self = .empty
        case .tooLarge(let triangles): self = .tooLarge(triangles: triangles)
        // Only USD needs a file, and only USD lacks a reader on some platforms: neither is
        // one of the formats MeshImport opens, so either here is a broken promise.
        case .needsFile, .unavailableOnThisPlatform: self = .malformed(error.localizedDescription)
        }
    }
}

extension TriangleMesh {
    /// Sampo3D's parts as one mesh (an item's components, an OBJ's groups), without triangles
    /// that have a corner that isn't finite: Sampo3D keeps them, and one NaN would make the
    /// whole object's bounds NaN.
    static func merged(_ parts: [ViewportMesh.Part]) -> TriangleMesh {
        merged(parts.map { part in
            let isFinite = part.positions.map { $0.x.isFinite && $0.y.isFinite && $0.z.isFinite }
            guard isFinite.contains(false) else { return TriangleMesh(positions: part.positions, indices: part.indices) }
            // Keep the finite triangles and only the positions they use.
            var positions: [SIMD3<Float>] = []
            var indices: [UInt32] = []
            var moved: [UInt32: UInt32] = [:]
            var t = 0
            while t + 2 < part.indices.count {
                let corners = part.indices[t...(t + 2)]
                t += 3
                guard corners.allSatisfy({ isFinite[Int($0)] }) else { continue }
                for i in corners {
                    if let j = moved[i] {
                        indices.append(j)
                    } else {
                        let j = UInt32(positions.count)
                        moved[i] = j
                        positions.append(part.positions[Int(i)])
                        indices.append(j)
                    }
                }
            }
            return TriangleMesh(positions: positions, indices: indices)
        })
    }
}

extension simd_double4x4 {
    /// A 3MF transform: twelve numbers, row-major 4×3, points as row vectors
    /// (`[x y z 1] · M`), so the translation is the last three; as columns, `M` transposed.
    init(_ transform: ThreeMFTransform) {
        let v = transform.values
        self.init(columns: (SIMD4(v[0], v[1], v[2], 0), SIMD4(v[3], v[4], v[5], 0),
                            SIMD4(v[6], v[7], v[8], 0), SIMD4(v[9], v[10], v[11], 1)))
    }
}
