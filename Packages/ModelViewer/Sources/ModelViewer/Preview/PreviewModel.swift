// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Sampo3DFormats
import simd

/// A model file read for looking at, not editing: Quick Look previews and thumbnails, and the
/// AR view. The mesh is reduced to a triangle target so a large file fits in an extension's
/// memory; the triangle count is the file's own.
public struct PreviewModel: Sendable {
    /// All objects together, centered on their bounds; mm, Z-up (D-15).
    public var mesh: TriangleMesh
    /// The size of the whole model, mm (X, Y, Z): the file's, or a reduced mesh's, which is
    /// within one clustering cell of it.
    public var size: SIMD3<Double>
    /// Triangles in the file, before any reduction.
    public var fileTriangleCount: Int
    public var objectCount: Int
    /// Whether `mesh` has fewer triangles than the file.
    public var isReduced: Bool { mesh.triangleCount < fileTriangleCount }

    public init(mesh: TriangleMesh, size: SIMD3<Double>, fileTriangleCount: Int, objectCount: Int) {
        self.mesh = mesh
        self.size = size
        self.fileTriangleCount = fileTriangleCount
        self.objectCount = objectCount
    }
}

public enum PreviewModelLoader {
    /// File types the loader reads.
    public static let supportedExtensions = MeshImport.supportedExtensions

    /// Files read whole (ASCII STL, 3MF, OBJ) are refused above this size rather than risk an
    /// extension's memory limit (`PreviewError.tooLarge`), until measurements on devices say how
    /// much the extensions hold (https://github.com/h3ckman/forge/issues/329). A binary STL
    /// streams, so it has no limit.
    public static let maxParsedFileBytes = 120 * 1024 * 1024

    /// Reads `url` through Sampo3D's budgeted read: a file of more than `targetTriangles`
    /// triangles is reduced to at most about that many. A binary STL is reduced as it streams,
    /// so only the reduced mesh is held, whatever its size; other files are read whole first,
    /// without normals (Sampo3D's "Reading within a memory budget"), and refused above
    /// `maxParsedFileBytes`.
    public static func load(contentsOf url: URL, targetTriangles: Int) throws -> PreviewModel {
        try load(contentsOf: url, targetTriangles: targetTriangles, maxWholeFileBytes: maxParsedFileBytes)
    }

    /// `load(contentsOf:targetTriangles:)` with the caller's own gate for files read whole: the
    /// app's pictures pass a higher one than the extensions' (`PreviewModelLoader.loadInApp` in the
    /// app), and tests a small one.
    public static func load(contentsOf url: URL, targetTriangles: Int, maxWholeFileBytes: Int) throws -> PreviewModel {
        let ext = url.pathExtension.lowercased()
        guard supportedExtensions.contains(ext) else { throw MeshImportError.unsupportedFormat(ext) }
        var options = ViewportReadOptions(readsNormals: false, targetTriangleCount: targetTriangles)
        if try isBinarySTL(url) {
            // It streams, so its triangles cost nothing until they're reduced: no limit on them.
            options.maximumTriangleCount = .max
        } else {
            let bytes = try fileBytes(url)
            guard bytes <= maxWholeFileBytes else { throw PreviewError.tooLarge(bytes: bytes) }
        }
        let mesh = try MeshImport.viewportMesh(fileExtension: ext) {
            try ViewportMesh(contentsOf: url, options: options)
        }
        let objects = try MeshImport.objects(in: mesh, name: url.deletingPathExtension().lastPathComponent)
        let placed = objects.map { object in
            object.placement.map { object.mesh.transformed(by: simd_double4x4(translation: $0)) } ?? object.mesh
        }
        let merged = placed.count == 1 ? placed[0] : TriangleMesh.merged(placed)
        return PreviewModel(mesh: merged.centered().mesh, size: merged.bounds.size,
                            fileTriangleCount: mesh.reducedFrom ?? merged.triangleCount, objectCount: objects.count)
    }

    /// Whether `url` is a binary STL: an `.stl` whose size is the 84-byte header plus the 50 bytes
    /// a triangle its header states (many binary files start with "solid" too, so the text
    /// prefix alone can't decide).
    static func isBinarySTL(_ url: URL) throws -> Bool {
        guard url.pathExtension.lowercased() == "stl" else { return false }
        let bytes = try fileBytes(url)
        guard bytes >= 84 else { return false }
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        guard let header = try handle.read(upToCount: 84), header.count == 84 else { return false }
        let count = header.withUnsafeBytes { Int(UInt32(littleEndian: $0.loadUnaligned(fromByteOffset: 80, as: UInt32.self))) }
        return 84 + count * 50 == bytes
    }

    private static func fileBytes(_ url: URL) throws -> Int {
        guard let bytes = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize else {
            throw CocoaError(.fileReadUnknown, userInfo: [NSURLErrorKey: url])
        }
        return bytes
    }
}

public enum PreviewError: Error, Equatable, LocalizedError {
    case tooLarge(bytes: Int)

    public var errorDescription: String? {
        switch self {
        case .tooLarge(let bytes):
            let size = ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)
            return String(localized: "This file (\(size)) is too large to preview here. Open it in Thingforge.", bundle: .module)
        }
    }
}

/// Vertex clustering: every vertex snaps to the average of the vertices in its grid cell, and
/// triangles that collapse are dropped. Coarse but fast, memory-bounded and shape-keeping:
/// what a preview needs (editing and slicing always use the full mesh). For a mesh already in
/// memory; a file is reduced while it's read (`PreviewModelLoader`).
public enum PreviewMesh {
    public static func reduce(_ mesh: TriangleMesh, maxTriangles: Int) -> TriangleMesh {
        guard mesh.triangleCount > maxTriangles, !mesh.bounds.isEmpty else { return mesh }
        var resolution = startResolution(maxTriangles: maxTriangles)
        for _ in 0..<6 {
            var clusters = Clusters(bounds: mesh.bounds, resolution: resolution, expectedTriangles: maxTriangles)
            for t in 0..<mesh.triangleCount {
                let (a, b, c) = mesh.triangle(t)
                clusters.add(a, b, c)
            }
            if clusters.triangleCount <= maxTriangles || resolution <= 4 { return clusters.mesh() }
            resolution = nextResolution(resolution, got: clusters.triangleCount, budget: maxTriangles)
        }
        return mesh
    }

    /// Cells along the longest side for a first try. A closed surface through an n³ grid
    /// leaves roughly 6–12 n² triangles.
    static func startResolution(maxTriangles: Int) -> Int {
        max(4, min(2_000, Int((Double(maxTriangles) / 6).squareRoot())))
    }

    static func nextResolution(_ resolution: Int, got: Int, budget: Int) -> Int {
        let shrink = (Double(budget) / Double(max(got, 1))).squareRoot() * 0.95
        return max(4, min(resolution - 1, Int(Double(resolution) * shrink)))
    }

    struct Clusters {
        let origin: SIMD3<Float>
        let cellsPerMM: SIMD3<Float>
        let cells: SIMD3<Int32>
        private var index: [UInt64: UInt32] = [:]
        private var sums: [SIMD3<Float>] = []
        private var counts: [Float] = []
        private(set) var indices: [UInt32] = []
        var triangleCount: Int { indices.count / 3 }

        init(bounds: Box3, resolution: Int, expectedTriangles: Int) {
            let size = SIMD3<Float>(simd_max(bounds.size, SIMD3(repeating: 1e-6)))
            let cell = size.max() / Float(resolution)
            origin = SIMD3<Float>(bounds.min)
            cellsPerMM = SIMD3(repeating: 1 / cell)
            cells = SIMD3<Int32>(simd_min(SIMD3<Float>(repeating: 2_000_000), (size / cell).rounded(.up) + 1))
            index.reserveCapacity(expectedTriangles / 2)
            indices.reserveCapacity(expectedTriangles * 3)
        }

        private mutating func cluster(_ p: SIMD3<Float>) -> UInt32 {
            let c = simd_clamp(SIMD3<Int32>(((p - origin) * cellsPerMM).rounded(.down)), .zero, cells &- 1)
            let key = UInt64(c.x) | UInt64(c.y) << 21 | UInt64(c.z) << 42
            if let i = index[key] {
                sums[Int(i)] += p
                counts[Int(i)] += 1
                return i
            }
            let i = UInt32(sums.count)
            index[key] = i
            sums.append(p)
            counts.append(1)
            return i
        }

        mutating func add(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ c: SIMD3<Float>) {
            let i = cluster(a), j = cluster(b), k = cluster(c)
            guard i != j, j != k, i != k else { return }
            indices.append(i); indices.append(j); indices.append(k)
        }

        func mesh() -> TriangleMesh {
            let positions = zip(sums, counts).map { $0 / $1 }
            return TriangleMesh(positions: positions, indices: indices)
        }
    }
}

extension simd_double4x4 {
    init(translation t: SIMD3<Double>) {
        self = matrix_identity_double4x4
        columns.3 = SIMD4(t.x, t.y, t.z, 1)
    }
}
