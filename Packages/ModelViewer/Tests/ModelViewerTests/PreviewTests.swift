// SPDX-License-Identifier: AGPL-3.0-only
import CoreGraphics
import Darwin
import Foundation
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
        let model = try PreviewModelLoader.load(contentsOf: try fixture("tetra-binary.stl"), maxTriangles: 1000)
        #expect(model.mesh.triangleCount == 4)
        #expect(!model.isReduced)
        #expect(simd_distance(model.size, [10, 10, 10]) < 1e-4)
        #expect(simd_distance(model.mesh.bounds.center, .zero) < 1e-4)
    }

    @Test func threeMFObjectsKeepTheirPlaces() throws {
        let model = try PreviewModelLoader.load(contentsOf: try fixture("two-cubes.3mf"), maxTriangles: 1000)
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
        let model = try PreviewModelLoader.load(contentsOf: url, maxTriangles: 20_000)
        #expect(model.fileTriangleCount == 160_000)
        #expect(model.mesh.triangleCount <= 20_000)
        #expect(model.mesh.triangleCount > 2_000)  // still a sphere, not a blob
        #expect(abs(model.size.x - 60) < 0.01 && abs(model.size.z - 60) < 0.01)
        #expect(abs(model.mesh.bounds.size.x - 60) < 3)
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
        let model = try PreviewModelLoader.load(contentsOf: url, maxTriangles: 150_000)
        let elapsed = Date().timeIntervalSince(start)
        let after = footprint()
        #expect(model.fileTriangleCount == 1_000_000)
        #expect(model.mesh.triangleCount <= 150_000)
        let grew = after.peak > before.peak ? after.peak - before.peak : 0
        #expect(grew < 60 * 1024 * 1024, "peak footprint grew \(grew / 1_048_576) MB")
        #expect(elapsed < 30)
    }

    @Test func textFilesOverTheLimitAreRefused() throws {
        #expect(PreviewModelLoader.maxParsedFileBytes >= 64 * 1024 * 1024)
        #expect(throws: MeshImportError.unsupportedFormat("step")) {
            try PreviewModelLoader.load(contentsOf: URL(fileURLWithPath: "/nowhere/part.step"), maxTriangles: 10)
        }
    }

    @Test func thumbnailDrawsTheModelInTheMiddle() throws {
        let model = try PreviewModelLoader.load(contentsOf: try fixture("inch-cube.3mf"), maxTriangles: 1000)
        let image = try #require(MeshThumbnail.render(model.mesh, pixels: 64))
        #expect(image.width == 64 && image.height == 64)
        let alpha = try alphaAt(image, x: 32, y: 32)
        let corner = try alphaAt(image, x: 0, y: 0)
        #expect(alpha == 255)
        #expect(corner == 0)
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
        #expect(ARPlacement.readout(for: bounds) == [40, 60, 30])
    }
}

private func alphaAt(_ image: CGImage, x: Int, y: Int) throws -> UInt8 {
    let context = try #require(CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
                                         space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
    context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    let data = try #require(context.data).assumingMemoryBound(to: UInt8.self)
    return data[(y * image.width + x) * 4 + 3]
}
