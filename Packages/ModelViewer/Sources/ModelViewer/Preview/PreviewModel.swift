// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Sampo3DFormats
import simd

/// A model file read for looking at, not editing: Quick Look previews and thumbnails, and the
/// AR view. The mesh is reduced to a triangle budget so a large file fits in an extension's
/// memory; the size and triangle count are the file's own.
public struct PreviewModel: Sendable {
    /// All objects together, centered on their bounds; mm, Z-up (D-15).
    public var mesh: TriangleMesh
    /// The size of the whole model as the file has it, mm (X, Y, Z).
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

    /// The most triangles a thumbnail reads whole (`ViewportReadOptions.maximumTriangleCount`).
    /// Sampo3D's readers hold about 290 bytes a triangle while they read, so about 30 MB here.
    public static let thumbnailReadLimit = 100_000
    /// The most triangles a Quick Look preview reads whole, about 90 MB while it reads.
    public static let previewReadLimit = 300_000

    /// Files read whole are refused above this size rather than risk an extension's memory
    /// limit; a binary STL over its read limit streams instead (below).
    public static let maxParsedFileBytes = 120 * 1024 * 1024

    /// How a file is read for a preview.
    enum Route: Equatable {
        /// Sampo3D's readers, the whole file, refused above the read limit.
        case whole
        /// A binary STL over the read limit: reduced while it streams from the mapped file.
        case streamingBinarySTL(triangles: Int)
    }

    /// Reads `url` and reduces it to at most about `maxTriangles` triangles. A file with more
    /// than `readLimit` triangles isn't held whole: a binary STL (most big downloads) is
    /// reduced while it streams; any other file is refused (`PreviewError.tooLarge`).
    public static func load(contentsOf url: URL, maxTriangles: Int, readLimit: Int) throws -> PreviewModel {
        let ext = url.pathExtension.lowercased()
        guard supportedExtensions.contains(ext) else { throw MeshImportError.unsupportedFormat(ext) }
        let data = try Data(contentsOf: url, options: .alwaysMapped)
        if case .streamingBinarySTL(let count) = route(data, fileExtension: ext, readLimit: readLimit) {
            return try BinarySTLStream.preview(data, triangles: count, maxTriangles: maxTriangles)
        }
        guard data.count <= maxParsedFileBytes else { throw PreviewError.tooLarge(bytes: data.count) }
        let objects: [ImportedObject]
        do {
            objects = try MeshImport.read(data, fileExtension: ext, name: url.deletingPathExtension().lastPathComponent,
                                          options: ViewportReadOptions(maximumTriangleCount: readLimit))
        } catch MeshImportError.tooLarge {
            throw PreviewError.tooLarge(bytes: data.count)
        }
        let placed = objects.map { object in
            object.placement.map { object.mesh.transformed(by: simd_double4x4(translation: $0)) } ?? object.mesh
        }
        let merged = placed.count == 1 ? placed[0] : TriangleMesh.merged(placed)
        let size = merged.bounds.size
        let reduced = PreviewMesh.reduce(merged, maxTriangles: maxTriangles).centered().mesh
        return PreviewModel(mesh: reduced, size: size, fileTriangleCount: merged.triangleCount, objectCount: objects.count)
    }

    static func route(_ data: Data, fileExtension: String, readLimit: Int) -> Route {
        guard fileExtension == "stl", let count = BinarySTLStream.triangleCount(data), count > readLimit else { return .whole }
        return .streamingBinarySTL(triangles: count)
    }
}

/// A binary STL reduced while it streams from a memory-mapped file, so only the reduced mesh
/// is ever held. Kept until Sampo3D can read within a memory budget
/// (https://github.com/h3ckman/sampo-3d/issues/69); everything else reads through Sampo3D.
enum BinarySTLStream {
    /// The triangle count a binary STL declares, when the file's size matches it (many binary
    /// files start with "solid" too, so the text prefix alone can't decide); nil otherwise.
    static func triangleCount(_ data: Data) -> Int? {
        guard data.count >= 84 else { return nil }
        let count = data.withUnsafeBytes { Int(UInt32(littleEndian: $0.loadUnaligned(fromByteOffset: 80, as: UInt32.self))) }
        return 84 + count * 50 == data.count ? count : nil
    }

    /// Two passes over the mapped bytes: bounds, then vertex clustering into a grid sized for
    /// the budget (fewer cells until the result fits).
    static func preview(_ data: Data, triangles count: Int, maxTriangles: Int) throws -> PreviewModel {
        var bounds = Box3.empty
        forEachTriangle(data, count: count) { a, b, c in
            bounds.formUnion(SIMD3<Double>(a)); bounds.formUnion(SIMD3<Double>(b)); bounds.formUnion(SIMD3<Double>(c))
        }
        guard !bounds.isEmpty else { throw MeshImportError.empty }
        var resolution = PreviewMesh.startResolution(maxTriangles: maxTriangles)
        for _ in 0..<6 {
            var clusters = PreviewMesh.Clusters(bounds: bounds, resolution: resolution, expectedTriangles: maxTriangles)
            forEachTriangle(data, count: count) { a, b, c in clusters.add(a, b, c) }
            if clusters.triangleCount <= maxTriangles || resolution <= 4 {
                let mesh = clusters.mesh()
                guard !mesh.isEmpty else { throw MeshImportError.empty }
                return PreviewModel(mesh: mesh.centered().mesh, size: bounds.size, fileTriangleCount: count, objectCount: 1)
            }
            resolution = PreviewMesh.nextResolution(resolution, got: clusters.triangleCount, budget: maxTriangles)
        }
        throw MeshImportError.malformed("the model can't be reduced for a preview")
    }

    /// Calls `body` with the corners of every triangle that has finite corners.
    private static func forEachTriangle(_ data: Data, count: Int, _ body: (SIMD3<Float>, SIMD3<Float>, SIMD3<Float>) -> Void) {
        let available = min(count, (data.count - 84) / 50)
        data.withUnsafeBytes { raw in
            func vertex(_ o: Int) -> SIMD3<Float> {
                SIMD3(Float(bitPattern: UInt32(littleEndian: raw.loadUnaligned(fromByteOffset: o, as: UInt32.self))),
                      Float(bitPattern: UInt32(littleEndian: raw.loadUnaligned(fromByteOffset: o + 4, as: UInt32.self))),
                      Float(bitPattern: UInt32(littleEndian: raw.loadUnaligned(fromByteOffset: o + 8, as: UInt32.self))))
            }
            for t in 0..<available {
                let base = 84 + t * 50 + 12  // skip the stored normal
                let a = vertex(base), b = vertex(base + 12), c = vertex(base + 24)
                if isFinite(a) && isFinite(b) && isFinite(c) { body(a, b, c) }
            }
        }
    }

    private static func isFinite(_ p: SIMD3<Float>) -> Bool { p.x.isFinite && p.y.isFinite && p.z.isFinite }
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
/// what a preview needs (editing and slicing always use the full mesh).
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
