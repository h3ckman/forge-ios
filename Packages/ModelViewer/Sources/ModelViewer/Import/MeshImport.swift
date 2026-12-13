// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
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

extension MeshImport {
    /// A 3MF's build items with their meshes as stored and their transforms apart, for
    /// reopening a plate Forge wrote exactly as it was; `read` bakes the transforms in.
    public static func placedObjects(in3MF data: Data, name: String) throws -> [PlacedObject] {
        try ThreeMFReader.placed(data, fallbackName: name).filter { !$0.mesh.isEmpty }
    }
}

public enum MeshImportError: Error, Equatable, LocalizedError {
    case unsupportedFormat(String)
    case empty
    case malformed(String)

    public var errorDescription: String? {
        switch self {
        case .unsupportedFormat(let ext): "Thingforge can't open .\(ext) files yet. Try STL, 3MF, or OBJ."
        case .empty: "The file has no triangles."
        case .malformed(let why): "The file looks damaged: \(why)."
        }
    }
}

/// Reads STL, OBJ, and 3MF files into meshes in millimeters, Z-up, the way desktop slicers
/// do: STL and OBJ have no units, so their numbers are millimeters; 3MF says its unit.
/// Written from scratch for Forge (no third-party code).
public enum MeshImport {
    public static let supportedExtensions = ["stl", "3mf", "obj"]

    public static func read(contentsOf url: URL) throws -> [ImportedObject] {
        let data = try Data(contentsOf: url, options: .mappedIfSafe)
        let name = url.deletingPathExtension().lastPathComponent
        return try read(data, fileExtension: url.pathExtension, name: name)
    }

    public static func read(_ data: Data, fileExtension: String, name: String) throws -> [ImportedObject] {
        let objects: [ImportedObject]
        switch fileExtension.lowercased() {
        case "stl": objects = [ImportedObject(name: name, mesh: try STLReader.read(data), placement: nil)]
        case "obj": objects = [ImportedObject(name: name, mesh: try OBJReader.read(data), placement: nil)]
        case "3mf": objects = try ThreeMFReader.read(data, fallbackName: name)
        default: throw MeshImportError.unsupportedFormat(fileExtension)
        }
        let nonEmpty = objects.filter { !$0.mesh.isEmpty }
        guard !nonEmpty.isEmpty else { throw MeshImportError.empty }
        return nonEmpty.map { object in
            let (mesh, offset) = object.mesh.centered()
            return ImportedObject(name: object.name, mesh: mesh, placement: object.placement.map { $0 + offset })
        }
    }
}

// MARK: - STL

enum STLReader {
    static func read(_ data: Data) throws -> TriangleMesh {
        if isBinary(data) { return try readBinary(data) }
        return try readASCII(data)
    }

    /// Binary if the size matches the triangle count in the header. Many binary files also
    /// start with "solid", so the text prefix alone can't decide.
    static func isBinary(_ data: Data) -> Bool {
        guard data.count >= 84 else { return false }
        let count = data.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: 80, as: UInt32.self) }
        return 84 + Int(UInt32(littleEndian: count)) * 50 == data.count
    }

    static func readBinary(_ data: Data) throws -> TriangleMesh {
        let count = data.withUnsafeBytes { Int(UInt32(littleEndian: $0.loadUnaligned(fromByteOffset: 80, as: UInt32.self))) }
        var positions = [SIMD3<Float>]()
        positions.reserveCapacity(count * 3)
        data.withUnsafeBytes { raw in
            func float(_ offset: Int) -> Float {
                Float(bitPattern: UInt32(littleEndian: raw.loadUnaligned(fromByteOffset: offset, as: UInt32.self)))
            }
            for t in 0..<count {
                let base = 84 + t * 50 + 12  // skip the stored normal: we recompute normals
                for v in 0..<3 {
                    let o = base + v * 12
                    positions.append(SIMD3(float(o), float(o + 4), float(o + 8)))
                }
            }
        }
        return try sanitized(positions)
    }

    static func readASCII(_ data: Data) throws -> TriangleMesh {
        guard let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) else {
            throw MeshImportError.malformed("not an STL file")
        }
        var positions = [SIMD3<Float>]()
        for line in text.split(whereSeparator: \.isNewline) {
            let parts = line.split(whereSeparator: { $0 == " " || $0 == "\t" })
            guard parts.first == "vertex" else { continue }
            guard parts.count >= 4, let x = Float(parts[1]), let y = Float(parts[2]), let z = Float(parts[3]) else {
                throw MeshImportError.malformed("a vertex line can't be read")
            }
            positions.append(SIMD3(x, y, z))
        }
        guard positions.count % 3 == 0 else { throw MeshImportError.malformed("a facet has the wrong number of vertices") }
        return try sanitized(positions)
    }

    /// Drops triangles with non-finite corners; one triangle per three positions.
    static func sanitized(_ positions: [SIMD3<Float>]) throws -> TriangleMesh {
        var kept = [SIMD3<Float>]()
        kept.reserveCapacity(positions.count)
        var t = 0
        while t + 2 < positions.count {
            let a = positions[t], b = positions[t + 1], c = positions[t + 2]
            if a.isFinite && b.isFinite && c.isFinite {
                kept.append(a); kept.append(b); kept.append(c)
            }
            t += 3
        }
        guard !kept.isEmpty else { throw MeshImportError.empty }
        return TriangleMesh(positions: kept, indices: (0..<UInt32(kept.count)).map { $0 })
    }
}

extension SIMD3 where Scalar == Float {
    var isFinite: Bool { x.isFinite && y.isFinite && z.isFinite }
}

// MARK: - OBJ

enum OBJReader {
    static func read(_ data: Data) throws -> TriangleMesh {
        guard let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) else {
            throw MeshImportError.malformed("not an OBJ file")
        }
        var positions = [SIMD3<Float>]()
        var indices = [UInt32]()
        for line in text.split(whereSeparator: \.isNewline) {
            let parts = line.split(whereSeparator: { $0 == " " || $0 == "\t" })
            guard let head = parts.first else { continue }
            if head == "v" {
                guard parts.count >= 4, let x = Float(parts[1]), let y = Float(parts[2]), let z = Float(parts[3]) else {
                    throw MeshImportError.malformed("a vertex line can't be read")
                }
                positions.append(SIMD3(x, y, z))
            } else if head == "f" {
                // "f 1 2 3", "f 1/1 2/2 3/3", "f 1//1 …", negative = relative to the end.
                var face = [UInt32]()
                for token in parts.dropFirst() {
                    guard let first = token.split(separator: "/", omittingEmptySubsequences: false).first,
                          let n = Int(first), n != 0 else {
                        throw MeshImportError.malformed("a face line can't be read")
                    }
                    let index = n > 0 ? n - 1 : positions.count + n
                    guard index >= 0, index < positions.count else {
                        throw MeshImportError.malformed("a face points to a missing vertex")
                    }
                    face.append(UInt32(index))
                }
                guard face.count >= 3 else { continue }
                for k in 1..<(face.count - 1) {  // fan: fine for the convex polygons OBJ exporters write
                    indices.append(face[0]); indices.append(face[k]); indices.append(face[k + 1])
                }
            }
        }
        guard !indices.isEmpty else { throw MeshImportError.empty }
        return TriangleMesh(positions: positions, indices: indices)
    }
}
