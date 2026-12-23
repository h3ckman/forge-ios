// SPDX-License-Identifier: AGPL-3.0-only
import CoreGraphics
import Darwin
import Foundation
import Synchronization
import Testing
import simd
@testable import ModelViewer

private func fixture(_ name: String) throws -> URL {
    try #require(Bundle.module.url(forResource: name, withExtension: nil, subdirectory: "Fixtures"))
}

/// A UV sphere of `radius` mm as binary STL, written a band at a time so the test itself
/// stays small: 2 × `segments` × `rings` triangles.
private func writeSphereSTL(to url: URL, radius: Float, segments: Int, rings: Int) throws {
    FileManager.default.createFile(atPath: url.path, contents: nil)
    let handle = try FileHandle(forWritingTo: url)
    defer { try? handle.close() }
    var header = Data(count: 80)
    var count = UInt32(2 * segments * rings).littleEndian
    header.append(Data(bytes: &count, count: 4))
    try handle.write(contentsOf: header)
    func point(_ i: Int, _ j: Int) -> SIMD3<Float> {
        let theta = Float(i) / Float(segments) * 2 * .pi
        let phi = Float(j) / Float(rings) * .pi
        return SIMD3(sin(phi) * cos(theta), sin(phi) * sin(theta), cos(phi)) * radius
    }
    for j in 0..<rings {
        var band = Data()
        band.reserveCapacity(segments * 100)
        func append(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ c: SIMD3<Float>) {
            var floats: [Float] = [0, 0, 0, a.x, a.y, a.z, b.x, b.y, b.z, c.x, c.y, c.z]
            band.append(Data(bytes: &floats, count: 48))
            band.append(contentsOf: [0, 0])
        }
        for i in 0..<segments {
            let a = point(i, j), b = point(i + 1, j), c = point(i + 1, j + 1), d = point(i, j + 1)
            append(a, d, c)
            append(a, c, b)
        }
        try handle.write(contentsOf: band)
    }
}

/// The same sphere as ASCII STL.
private func writeASCIISphereSTL(to url: URL, radius: Float, segments: Int, rings: Int) throws {
    func point(_ i: Int, _ j: Int) -> SIMD3<Float> {
        let theta = Float(i) / Float(segments) * 2 * .pi
        let phi = Float(j) / Float(rings) * .pi
        return SIMD3(sin(phi) * cos(theta), sin(phi) * sin(theta), cos(phi)) * radius
    }
    var text = "solid sphere\n"
    func append(_ corners: SIMD3<Float>...) {
        text += "facet normal 0 0 0\nouter loop\n"
        for p in corners { text += "vertex \(p.x) \(p.y) \(p.z)\n" }
        text += "endloop\nendfacet\n"
    }
    for j in 0..<rings {
        for i in 0..<segments {
            let a = point(i, j), b = point(i + 1, j), c = point(i + 1, j + 1), d = point(i, j + 1)
            append(a, d, c)
            append(a, c, b)
        }
    }
    text += "endsolid sphere\n"
    try text.write(to: url, atomically: true, encoding: .utf8)
}

/// The same sphere as OBJ, its corners shared.
private func writeOBJSphere(to url: URL, radius: Float, segments: Int, rings: Int) throws {
    var text = "o sphere\n"
    for j in 0...rings {
        for i in 0..<segments {
            let theta = Float(i) / Float(segments) * 2 * .pi
            let phi = Float(j) / Float(rings) * .pi
            let p = SIMD3(sin(phi) * cos(theta), sin(phi) * sin(theta), cos(phi)) * radius
            text += "v \(p.x) \(p.y) \(p.z)\n"
        }
    }
    func index(_ i: Int, _ j: Int) -> Int { j * segments + i % segments + 1 }
    for j in 0..<rings {
        for i in 0..<segments {
            let a = index(i, j), b = index(i + 1, j), c = index(i + 1, j + 1), d = index(i, j + 1)
            text += "f \(a) \(d) \(c)\nf \(a) \(c) \(b)\n"
        }
    }
    try text.write(to: url, atomically: true, encoding: .utf8)
}

/// Set once, read from any thread.
private final class Flag: Sendable {
    private let state = Mutex(false)
    var isSet: Bool { state.withLock { $0 } }
    func set() { state.withLock { $0 = true } }
}

/// The process's physical footprint and its peak so far, bytes (what jetsam counts).
private func footprint() -> (now: UInt64, peak: UInt64) {
    var info = task_vm_info_data_t()
    var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
    let result = withUnsafeMutablePointer(to: &info) {
        $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count) }
    }
    guard result == KERN_SUCCESS else { return (0, 0) }
    return (info.phys_footprint, info.ledger_phys_footprint_peak > 0 ? UInt64(info.ledger_phys_footprint_peak) : info.phys_footprint)
}

@Suite("Preview") struct PreviewTests {
    @Test func smallFilesAreKeptWhole() throws {
        let model = try PreviewModelLoader.load(contentsOf: try fixture("tetra-binary.stl"), targetTriangles: 1000)
        #expect(model.mesh.triangleCount == 4)
        #expect(!model.isReduced)
        #expect(simd_distance(model.size, [10, 10, 10]) < 1e-4)
        #expect(simd_distance(model.mesh.bounds.center, .zero) < 1e-4)
    }

    @Test func threeMFObjectsKeepTheirPlaces() throws {
        let model = try PreviewModelLoader.load(contentsOf: try fixture("two-cubes.3mf"), targetTriangles: 1000)
        #expect(model.objectCount == 2)
        let whole = try MeshImport.read(contentsOf: try fixture("two-cubes.3mf"))
        #expect(model.mesh.triangleCount == whole.reduce(0) { $0 + $1.mesh.triangleCount })
        // Two 10 mm cubes apart on the plate: wider than one cube.
        #expect(model.size.x > 10 || model.size.y > 10)
    }

    @Test func reductionStaysWithinTheBudgetAndKeepsTheSize() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("sphere-\(UUID()).stl")
        defer { try? FileManager.default.removeItem(at: url) }
        try writeSphereSTL(to: url, radius: 30, segments: 400, rings: 200)  // 160 000 triangles
        let model = try PreviewModelLoader.load(contentsOf: url, targetTriangles: 20_000)
        #expect(model.fileTriangleCount == 160_000)
        #expect(model.isReduced)
        #expect(model.mesh.triangleCount <= 20_000)
        #expect(model.mesh.triangleCount > 2_000)  // still a sphere, not a blob
        // The reduced mesh's size, within a clustering cell (about 1 mm here) of the file's.
        #expect(abs(model.size.x - 60) < 3 && abs(model.size.z - 60) < 3)
    }

    /// A million-triangle binary STL (50 MB) previews within an extension's memory: the
    /// file is mapped, not read, and only the reduced mesh is held.
    @Test func largeBinarySTLStaysWithinExtensionMemory() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("big-\(UUID()).stl")
        defer { try? FileManager.default.removeItem(at: url) }
        try writeSphereSTL(to: url, radius: 80, segments: 2000, rings: 250)
        let size = try #require(try FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int)
        #expect(size == 84 + 1_000_000 * 50)

        let before = footprint()
        let start = Date()
        let model = try PreviewModelLoader.load(contentsOf: url, targetTriangles: 150_000)
        let elapsed = Date().timeIntervalSince(start)
        let after = footprint()
        #expect(model.fileTriangleCount == 1_000_000)
        #expect(model.mesh.triangleCount <= 150_000)
        let grew = after.peak > before.peak ? after.peak - before.peak : 0
        #expect(grew < 60 * 1024 * 1024, "peak footprint grew \(grew / 1_048_576) MB")
        #expect(elapsed < 30)
    }

    /// A file over the target is reduced, never refused: a binary STL as it streams, a text
    /// STL and an OBJ after they're read whole.
    @Test func filesOverTheTargetAreReducedNotRefused() throws {
        let binary = FileManager.default.temporaryDirectory.appendingPathComponent("sphere-\(UUID()).stl")
        let text = FileManager.default.temporaryDirectory.appendingPathComponent("sphere-ascii-\(UUID()).stl")
        let obj = FileManager.default.temporaryDirectory.appendingPathComponent("sphere-\(UUID()).obj")
        defer {
            for url in [binary, text, obj] { try? FileManager.default.removeItem(at: url) }
        }
        try writeSphereSTL(to: binary, radius: 30, segments: 100, rings: 50)  // 10 000 triangles
        try writeASCIISphereSTL(to: text, radius: 30, segments: 100, rings: 50)
        try writeOBJSphere(to: obj, radius: 30, segments: 100, rings: 50)
        #expect(try PreviewModelLoader.isBinarySTL(binary))
        #expect(try !PreviewModelLoader.isBinarySTL(text))
        for url in [binary, text, obj] {
            let model = try PreviewModelLoader.load(contentsOf: url, targetTriangles: 1_000)
            #expect(model.fileTriangleCount == 10_000, "\(url.lastPathComponent)")
            #expect(model.mesh.triangleCount <= 1_000 && model.mesh.triangleCount > 100, "\(url.lastPathComponent)")
            #expect(abs(model.size.x - 60) < 8, "\(url.lastPathComponent)")
        }
    }

    /// Files read whole are refused past the gate with "too large"; a binary STL streams, so
    /// the gate never stops it.
    @Test func filesReadWholeAreRefusedPastTheGate() throws {
        #expect(PreviewModelLoader.maxParsedFileBytes == 120 * 1024 * 1024)
        let binary = try fixture("tetra-binary.stl")
        let streamed = try PreviewModelLoader.load(contentsOf: binary, targetTriangles: 1000, maxWholeFileBytes: 10)
        #expect(streamed.fileTriangleCount == 4)
        for name in ["tetra-ascii.stl", "quad-pyramid.obj", "two-cubes.3mf"] {
            let url = try fixture(name)
            let bytes = try #require(try url.resourceValues(forKeys: [.fileSizeKey]).fileSize)
            #expect(throws: PreviewError.tooLarge(bytes: bytes), "\(name)") {
                try PreviewModelLoader.load(contentsOf: url, targetTriangles: 1000, maxWholeFileBytes: 10)
            }
            #expect(throws: Never.self, "\(name)") {
                try PreviewModelLoader.load(contentsOf: url, targetTriangles: 1000, maxWholeFileBytes: bytes)
            }
        }
    }

    @Test func unsupportedFormatsAreRefused() throws {
        #expect(throws: MeshImportError.unsupportedFormat("step")) {
            try PreviewModelLoader.load(contentsOf: URL(fileURLWithPath: "/nowhere/part.step"), targetTriangles: 10)
        }
    }

    @Test func thumbnailDrawsTheModelInTheMiddle() throws {
        let model = try PreviewModelLoader.load(contentsOf: try fixture("inch-cube.3mf"), targetTriangles: 1000)
        let image = try #require(ModelSnapshot.render(model.mesh, pixels: 64))
        #expect(image.width == 64 && image.height == 64)
        let alpha = try alphaAt(image, x: 32, y: 32)
        let corner = try alphaAt(image, x: 0, y: 0)
        #expect(alpha == 255)
        #expect(corner == 0)
    }

    /// What drawing one thumbnail at the cap costs, measured on its own: the footprint is
    /// sampled while the render runs on another thread, from just before it starts. Sampo3D's
    /// snapshot holds 2×2 samples a pixel at 20 bytes, about 21 MB at 512 pixels and 84 MB at 1024,
    /// so the bounds catch both a render that isn't measured and one drawn past the cap. Whether
    /// it fits a thumbnail extension's limit is checked on a device.
    @Test func thumbnailRenderMemoryAtTheCap() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("big-thumb-\(UUID()).stl")
        defer { try? FileManager.default.removeItem(at: url) }
        try writeSphereSTL(to: url, radius: 80, segments: 2000, rings: 250)
        let mesh = try PreviewModelLoader.load(contentsOf: url, targetTriangles: 40_000).mesh
        #expect(mesh.triangleCount > 20_000)

        let finished = Flag()
        let baseline = footprint().now
        var peak = baseline
        let start = Date()
        let render = Task.detached {
            defer { finished.set() }
            return ModelSnapshot.render(mesh, pixels: ModelSnapshot.thumbnailPixels)?.width
        }
        while !finished.isSet {
            peak = max(peak, footprint().now)
            try await Task.sleep(for: .milliseconds(2))
        }
        let width = await render.value
        let elapsed = Date().timeIntervalSince(start)
        #expect(width == ModelSnapshot.thumbnailPixels)
        let grew = Double(peak - baseline) / 1_048_576
        #expect(grew > 10 && grew < 48, "the render's footprint grew \(grew) MB")
        #expect(elapsed < 10)
    }

    @Test func embeddedThreeMFThumbnail() throws {
        let png = try #require(ThreeMFThumbnail.embedded(contentsOf: try fixture("thumbnail-cube.3mf")))
        #expect(png.starts(with: [0x89, 0x50, 0x4E, 0x47]))
        #expect(ThreeMFThumbnail.embedded(contentsOf: try fixture("inch-cube.3mf")) == nil)
    }

    @Test func arPlacementIsLifeSizeYUpOnTheSurface() {
        let bounds = Box3(min: [10, 20, 5], max: [50, 80, 35])  // 40 × 60 × 30 mm
        let m = ARPlacement.transform(for: bounds)
        func apply(_ p: SIMD3<Double>) -> SIMD3<Float> {
            let r = m * SIMD4<Float>(Float(p.x), Float(p.y), Float(p.z), 1)
            return SIMD3(r.x, r.y, r.z)
        }
        // Bottom center lands on the anchor.
        #expect(simd_distance(apply([30, 50, 5]), .zero) < 1e-6)
        // The top is 30 mm = 0.03 m up (+Y).
        #expect(simd_distance(apply([30, 50, 35]), [0, 0.03, 0]) < 1e-6)
        // +X stays +X; Forge's +Y (away from the viewer on the bed) goes to RealityKit's −Z.
        #expect(simd_distance(apply([50, 50, 5]), [0.02, 0, 0]) < 1e-6)
        #expect(simd_distance(apply([30, 80, 5]), [0, 0, -0.03]) < 1e-6)
    }

    @Test func arMeshIsBakedLifeSizeInMetresYUp() {
        // A 40 × 60 × 30 mm box somewhere on the plate, one face per side.
        let box = Box3(min: [110, 95, 2], max: [150, 155, 32])
        let corners: [SIMD3<Float>] = (0..<8).map { i in
            SIMD3(Float(i & 1 == 0 ? box.min.x : box.max.x),
                  Float(i & 2 == 0 ? box.min.y : box.max.y),
                  Float(i & 4 == 0 ? box.min.z : box.max.z))
        }
        // Outward-facing triangles (counter-clockwise seen from outside).
        let faces: [UInt32] = [0, 2, 1, 1, 2, 3,  4, 5, 6, 5, 7, 6,  0, 1, 4, 1, 5, 4,
                               2, 6, 3, 3, 6, 7,  0, 4, 2, 2, 4, 6,  1, 3, 5, 3, 7, 5]
        let mesh = TriangleMesh(positions: corners, indices: faces)
        let placed = ARPlacement.placedMesh(mesh)
        let b = placed.bounds
        // Width stays on X, height (Forge Z) goes to Y, depth (Forge Y) to Z; all in metres.
        #expect(abs(b.size.x - 0.040) < 1e-6)
        #expect(abs(b.size.y - 0.030) < 1e-6)
        #expect(abs(b.size.z - 0.060) < 1e-6)
        // Standing on the origin, footprint centered on it.
        #expect(abs(b.min.y) < 1e-6)
        #expect(abs(b.center.x) < 1e-6 && abs(b.center.z) < 1e-6)
        // A rotation, not a mirror: the top face (triangle 2, Forge +Z) still faces out, now +Y.
        let p = placed.positions, i = placed.indices.map(Int.init)
        let normal = simd_normalize(simd_cross(p[i[7]] - p[i[6]], p[i[8]] - p[i[6]]))
        #expect(simd_distance(normal, [0, 1, 0]) < 1e-5)
        #expect(abs(placed.volume / (mesh.volume * 1e-9) - 1) < 1e-4)
    }

    @Test func arFileNameIsSafe() {
        #expect(ARModelFile.fileName(for: "Benchy") == "Benchy.usdz")
        #expect(ARModelFile.fileName(for: "Bracket 2/3: left") == "Bracket 2-3- left.usdz")
        #expect(ARModelFile.fileName(for: " ..") == "Model.usdz")
        #expect(ARModelFile.fileName(for: String(repeating: "a", count: 300)).count == 105)
    }

    @Test func arFileSaysMetresAndYUpAndHoldsTheMesh() throws {
        let mesh = TriangleMesh(positions: [[10, 10, 0], [30, 10, 0], [10, 40, 0], [10, 10, 25]],
                                indices: [0, 2, 1, 0, 1, 3, 0, 3, 2, 1, 2, 3])
        let text = ARModelFile.usda(mesh)
        #expect(text.hasPrefix("#usda 1.0"))
        #expect(text.contains("metersPerUnit = 1\n"))
        #expect(text.contains("upAxis = \"Y\""))
        #expect(text.contains("defaultPrim = \"Model\""))
        #expect(text.contains("int[] faceVertexCounts = [3,3,3,3]"))
        #expect(text.contains("int[] faceVertexIndices = [0,2,1,0,1,3,0,3,2,1,2,3]"))
        // 20 × 30 × 25 mm → metres, Y-up, standing on the origin.
        let extent = try #require(text.firstMatch(of: /float3\[\] extent = \[\(([^)]*)\), \(([^)]*)\)\]/))
        let lo = extent.1.split(separator: ",").compactMap { Float($0) }
        let hi = extent.2.split(separator: ",").compactMap { Float($0) }
        #expect(lo.count == 3 && hi.count == 3)
        #expect(abs(hi[0] - lo[0] - 0.020) < 1e-6)
        #expect(abs(hi[1] - lo[1] - 0.025) < 1e-6 && abs(lo[1]) < 1e-6)
        #expect(abs(hi[2] - lo[2] - 0.030) < 1e-6)
        #expect(text.contains("interpolation = \"faceVarying\""))
        #expect(text.contains("uniform bool doubleSided = 1"))
    }

    @Test func sizeTextReadsWidthDepthHeight() {
        #expect(SizeText.millimetres([40, 60, 30.25]).contains("40.0"))
        #expect(SizeText.millimetres([40, 60, 30.25]).hasSuffix("mm"))
    }
}

private func alphaAt(_ image: CGImage, x: Int, y: Int) throws -> UInt8 {
    let context = try #require(CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
                                         space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
    context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    let data = try #require(context.data).assumingMemoryBound(to: UInt8.self)
    return data[(y * image.width + x) * 4 + 3]
}
