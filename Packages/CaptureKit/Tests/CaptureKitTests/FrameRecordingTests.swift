// SPDX-License-Identifier: MPL-2.0
import Foundation
import ImageIO
import simd
import Testing
@testable import CaptureKit

@Suite("Recorded frames")
struct FrameRecordingTests {
    func temporaryFolder() -> URL {
        FileManager.default.temporaryDirectory.appending(path: "frames-\(UUID().uuidString)")
    }

    @Test func aRecordingReadsBackAsItWasWritten() throws {
        let folder = temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let frames = SyntheticFrames.orbit(count: 3)
        let writer = try FrameRecordingWriter(directory: folder, source: "synthetic")
        for frame in frames { try writer.append(frame) }
        try writer.finish()

        let recording = try FrameRecording(contentsOf: folder)
        #expect(recording.count == 3)
        #expect(recording.manifest.source == "synthetic")
        #expect(recording.manifest.frames.map(\.timestamp) == [0, 0.1, 0.2])
        for (index, original) in frames.enumerated() {
            let read = try recording.frame(at: index)
            #expect(read.imageSize == original.imageSize)
            #expect(read.intrinsics == original.intrinsics)
            #expect(read.cameraTransform == original.cameraTransform)

            let (a, b) = (try #require(original.depth), try #require(read.depth))
            #expect(b.width == a.width && b.height == a.height)
            #expect(b.confidence == a.confidence)
            let worst = zip(a.meters, b.meters).map { abs($0 - $1) }.max() ?? 0
            #expect(worst <= Float(FrameRecordingManifest.defaultDepthUnit / 2) + 1e-6)  // a twentieth of a millimeter

            // Measuring a recorded frame gives what the original gave, within the depth step.
            let p = try #require(read.depthPoint(atNormalizedImage: [0.5, 0.5]))
            let q = try #require(original.depthPoint(atNormalizedImage: [0.5, 0.5]))
            #expect(simd_distance(p.world, q.world) < 0.0002)

            // HEIC is lossy: the same picture, near enough.
            let (x, y) = (try #require(original.image), try #require(read.image))
            #expect(y.width == x.width && y.height == x.height)
            let difference = zip(x.rgba, y.rgba).enumerated().filter { $0.offset % 4 != 3 }.map { abs(Int($0.element.0) - Int($0.element.1)) }
            #expect(Double(difference.reduce(0, +)) / Double(difference.count) < 6)
        }
    }

    @Test func imagesCarryNoMetadata() throws {
        let folder = temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let writer = try FrameRecordingWriter(directory: folder, source: "synthetic")
        try writer.append(SyntheticFrames.frame(at: 0))
        try writer.finish()
        let path = try #require(writer.manifest.frames.first?.image)
        let source = try #require(CGImageSourceCreateWithURL(folder.appending(path: path) as CFURL, nil))
        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] ?? [:]
        // ImageIO may describe the pixels (their size); nothing about the device, place or time.
        let exif = properties[kCGImagePropertyExifDictionary] as? [CFString: Any] ?? [:]
        let tiff = properties[kCGImagePropertyTIFFDictionary] as? [CFString: Any] ?? [:]
        #expect(properties[kCGImagePropertyGPSDictionary] == nil)
        #expect(Set(exif.keys).isSubset(of: [kCGImagePropertyExifPixelXDimension, kCGImagePropertyExifPixelYDimension, kCGImagePropertyExifColorSpace]))
        #expect(tiff[kCGImagePropertyTIFFMake] == nil && tiff[kCGImagePropertyTIFFModel] == nil && tiff[kCGImagePropertyTIFFDateTime] == nil)
    }

    @Test func aFakeEngineReplaysARecording() async throws {
        let folder = temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let writer = try FrameRecordingWriter(directory: folder, source: "synthetic")
        for frame in SyntheticFrames.orbit(count: 2, withImages: false) { try writer.append(frame) }
        try writer.finish()
        #expect(writer.manifest.frames.allSatisfy { $0.image == nil })

        let engine = await FakeCameraEngine(source: try FrameRecording(contentsOf: folder), framesPerSecond: 0)
        let point = await engine.current?.depthPoint(atNormalizedImage: [0.5, 0.5])
        #expect(abs((point?.world.z ?? 0) - SyntheticFrames.boxSize.z / 2) < 0.001)
    }

    @Test func aNewerFormatIsRefused() throws {
        let folder = temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var manifest = FrameRecordingManifest(source: "arkit")
        manifest.format = 2
        try JSONEncoder().encode(manifest).write(to: folder.appending(path: FrameRecordingManifest.fileName))
        #expect(throws: FrameRecordingManifest.ReadError.unsupportedFormat(2)) { try FrameRecording(contentsOf: folder) }
    }

    @Test func depthStepsSaturateAndKeepNothingAsNothing() {
        let depth = DepthMap(width: 4, height: 1, meters: [0, .nan, 1.2345, 9])
        #expect(depth.steps(unit: 0.0001) == [0, 0, 12345, 65535])
    }

    @Test func theSpecExampleDecodes() throws {
        let url = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../../../spec/examples/camera-frames.json")
        let manifest = try JSONDecoder().decode(FrameRecordingManifest.self, from: Data(contentsOf: url))
        #expect(manifest.format == FrameRecordingManifest.currentFormat)
        #expect(manifest.frames.allSatisfy { $0.intrinsics.count == 9 && $0.cameraTransform.count == 16 && $0.imageSize.count == 2 })
    }
}
