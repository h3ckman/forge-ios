// SPDX-License-Identifier: MPL-2.0
import CoreGraphics
import CoreVideo
import Foundation
import ImageIO
import simd
import Testing
import UniformTypeIdentifiers
@testable import CaptureKit

/// The depth kept with photos (docs/plans/create-camera.md, E3), on synthetic frames.
@Suite("Depth kept with photos")
@MainActor
struct PhotoDepthTests {
    static let frame = SyntheticFrames.frame(at: 0.4, withImage: false)

    @Test func millimetersRoundAndKeepZeroForNoDepth() {
        #expect(PhotoDepth.millimeters(0.3504) == 350)
        #expect(PhotoDepth.millimeters(0) == 0)
        #expect(PhotoDepth.millimeters(-1) == 0)
        #expect(PhotoDepth.millimeters(.nan) == 0)
        #expect(PhotoDepth.millimeters(.infinity) == 0)
        #expect(PhotoDepth.millimeters(70) == 65_535)
    }

    /// In `depth/`, out of `photos/`, which reconstruction reads whole as images.
    @Test func theFilesTakeThePhotosName() {
        let files = PhotoDepth.files(forPhoto: "photos/photo-001.heic")
        #expect(files.map == "depth/photo-001.png")
        #expect(files.intrinsics == "depth/photo-001.json")
    }

    /// Writing into a capture folder leaves `photos/` alone, for reconstruction.
    @Test func writingKeepsPhotosClean() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("depth-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let depth = try #require(PhotoDepth(frame: Self.frame))
        let files = try depth.write(forPhoto: "photos/photo-007.heic", in: folder)
        #expect(files.map == "depth/photo-007.png")
        let read = try PhotoDepth.read(png: Data(contentsOf: folder.appendingPathComponent(files.map)),
                                       intrinsics: Data(contentsOf: folder.appendingPathComponent(files.intrinsics)))
        #expect(read.map.width == depth.map.width)
        #expect(!FileManager.default.fileExists(atPath: folder.appendingPathComponent("photos").path))
    }

    @Test func aFrameWithoutDepthKeepsNone() {
        #expect(PhotoDepth(frame: SyntheticFrames.frame(at: 0, withImage: false).withoutDepth) == nil)
    }

    /// A synthetic frame's depth survives the PNG and JSON to the millimeter, with its
    /// intrinsics, pose and orientation.
    @Test func theFilesRoundTrip() throws {
        let depth = try #require(PhotoDepth(frame: Self.frame, photoOrientation: 6, sameFrame: false))
        let png = try depth.pngData()
        let json = try depth.intrinsicsJSON()
        let read = try PhotoDepth.read(png: png, intrinsics: json)

        #expect(read.map.width == depth.map.width && read.map.height == depth.map.height)
        for (a, b) in zip(read.map.meters, depth.map.meters) {
            let expected = Float(PhotoDepth.millimeters(b)) / 1000
            #expect(a == expected)
        }
        #expect(read.imageSize == depth.imageSize)
        #expect(read.intrinsics == depth.intrinsics)
        #expect(read.cameraTransform == depth.cameraTransform)
        #expect(read.photoOrientation == 6)
        #expect(read.sameFrame == false)
    }

    /// A point unprojected from the saved depth lands within a millimeter of the frame's own.
    @Test func savedDepthPlacesPointsAsTheFrameDoes() throws {
        let depth = try #require(PhotoDepth(frame: Self.frame))
        let read = try PhotoDepth.read(png: depth.pngData(), intrinsics: depth.intrinsicsJSON())
        let saved = CameraFrame(timestamp: 0, imageSize: read.imageSize, intrinsics: read.intrinsics,
                                cameraTransform: try #require(read.cameraTransform), depth: read.map)
        for point in [SIMD2(0.5, 0.5), SIMD2(0.4, 0.6)] {
            let a = try #require(Self.frame.depthPoint(atNormalizedImage: point))
            let b = try #require(saved.depthPoint(atNormalizedImage: point))
            #expect(simd_distance(a.world, b.world) < 0.001)
        }
    }

    @Test func thePNGIsSixteenBitGray() throws {
        let depth = try #require(PhotoDepth(frame: Self.frame))
        let source = try #require(CGImageSourceCreateWithData(try depth.pngData() as CFData, nil))
        #expect(CGImageSourceGetType(source) as String? == UTType.png.identifier)
        let image = try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
        #expect(image.bitsPerComponent == 16)
        #expect(image.colorSpace?.model == .monochrome)
    }

    /// The intrinsics file has the keys `spec/capture.schema.json` describes.
    @Test func theIntrinsicsFileMatchesTheSchema() throws {
        let depth = try #require(PhotoDepth(frame: Self.frame))
        let object = try #require(try JSONSerialization.jsonObject(with: depth.intrinsicsJSON()) as? [String: Any])
        let schema = try Self.schema()
        let definition = try #require((schema["$defs"] as? [String: Any])?["depthIntrinsics"] as? [String: Any])
        let required = try #require(definition["required"] as? [String])
        let properties = try #require(definition["properties"] as? [String: Any])
        for key in required { #expect(object[key] != nil, "missing \(key)") }
        for key in object.keys { #expect(properties[key] != nil, "\(key) isn't in the schema") }
        #expect(object["depthUnit"] as? String == "mm")
        #expect((object["cameraTransform"] as? [Double])?.count == 16)
        #expect(object["fx"] as? Double == Double(Self.frame.intrinsics[0][0]))
    }

    /// The example in `spec/examples/` reads as the app writes it.
    @Test func theSpecExampleDecodes() throws {
        let url = Self.repo.appendingPathComponent("spec/examples/photo-depth-intrinsics.json")
        let file = try JSONDecoder().decode(IntrinsicsFile.self, from: Data(contentsOf: url))
        #expect(file.depthWidth == 256 && file.imageWidth == 1920)
        #expect(file.transform != nil)
        #expect(file.matrix[2][2] == 1)
    }

    @Test func aPhotoWithoutDepthSaysSo() throws {
        #expect(PhotoDepth.embeddedDepthSize(in: try Self.jpeg()) == nil)
        #expect(PhotoDepth.embeddedDepthSize(in: Data("not an image".utf8)) == nil)
    }

    /// A photo with a depth map inside it, as AVFoundation writes Scan's HEICs, is recognized.
    @Test func aPhotoWithDepthInsideSaysSo() throws {
        let depth = try #require(PhotoDepth(frame: Self.frame))
        let photo = try Self.jpeg(embedding: depth.map)
        let size = try #require(PhotoDepth.embeddedDepthSize(in: photo))
        #expect(size.width == depth.map.width && size.height == depth.map.height)
    }

    /// The fake engine's photos carry their frame's depth, through `LiveCamera`.
    @Test func theFakeEnginesPhotosCarryDepth() async throws {
        let engine = FakeCameraEngine(source: SyntheticFrames.orbit(count: 4))
        let camera = LiveCamera(engine: engine)
        await camera.start()
        let photo = try await camera.takePhotoWithDepth()
        let depth = try #require(photo.depth)
        #expect(depth.map == engine.current?.depth)
        #expect(depth.sameFrame)
        #expect(camera.conditions.photoCount == 1)
    }

    // MARK: Helpers

    static let repo = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()

    static func schema() throws -> [String: Any] {
        let url = repo.appendingPathComponent("spec/capture.schema.json")
        return try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
    }

    /// A small JPEG, with `depth` stored inside as auxiliary depth data when given.
    static func jpeg(embedding depth: DepthMap? = nil) throws -> Data {
        let context = try #require(CGContext(data: nil, width: 64, height: 48, bitsPerComponent: 8, bytesPerRow: 0,
                                             space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        context.setFillColor(CGColor(red: 0.5, green: 0.5, blue: 0.5, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 64, height: 48))
        let image = try #require(context.makeImage())
        let out = NSMutableData()
        let destination = try #require(CGImageDestinationCreateWithData(out, UTType.jpeg.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, image, nil)
        if let depth {
            var floats = depth.meters
            let data = Data(bytes: &floats, count: floats.count * 4)
            let info: [CFString: Any] = [
                kCGImageAuxiliaryDataInfoData: data,
                kCGImageAuxiliaryDataInfoDataDescription: [
                    kCGImagePropertyWidth: depth.width,
                    kCGImagePropertyHeight: depth.height,
                    kCGImagePropertyBytesPerRow: depth.width * 4,
                    kCGImagePropertyPixelFormat: kCVPixelFormatType_DepthFloat32,
                ] as [CFString: Any],
            ]
            CGImageDestinationAddAuxiliaryDataInfo(destination, kCGImageAuxiliaryDataTypeDepth, info as CFDictionary)
        }
        #expect(CGImageDestinationFinalize(destination))
        return out as Data
    }
}

extension CameraFrame {
    var withoutDepth: CameraFrame {
        var frame = self
        frame.depth = nil
        return frame
    }
}
