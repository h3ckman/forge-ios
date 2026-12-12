// SPDX-License-Identifier: MPL-2.0
import Foundation
import simd

/// Where camera frames come from for `FakeCameraEngine`: frames made by code, or a recording.
public protocol CameraFrameSource: Sendable {
    var count: Int { get }
    func frame(at index: Int) throws -> CameraFrame
}

extension Array: CameraFrameSource where Element == CameraFrame {
    public func frame(at index: Int) throws -> CameraFrame { self[index] }
}

/// A folder of recorded camera frames (`spec/camera-frames.schema.json`):
/// ```
/// <name>/
///   recording.json             # this manifest: per frame, its time, intrinsics, pose and files
///   frames/000000.heic         # the camera image, sensor orientation, no metadata
///   frames/000000-depth.png    # 16-bit grey: depth in steps of `depthUnit` meters, 0 = none
///   frames/000000-confidence.png  # 8-bit grey: 0 low, 1 medium, 2 high
/// ```
/// Recorded on a device by Settings › Developer › Record Camera Frames, read back here so the
/// fake engine can replay a real part (docs/plans/create-camera.md, E0).
public struct FrameRecordingManifest: Codable, Sendable, Equatable {
    public static let fileName = "recording.json"
    public static let currentFormat = 1

    public var format: Int
    /// Where the frames came from: `arkit` or `synthetic`.
    public var source: String
    /// Meters per step in the depth PNGs.
    public var depthUnit: Double
    public var frames: [Frame]

    public struct Frame: Codable, Sendable, Equatable {
        /// Seconds since the first frame.
        public var timestamp: Double
        /// The image's path inside the recording; `nil` when not kept.
        public var image: String?
        /// The camera image's width and height, which `intrinsics` refer to.
        public var imageSize: [Int]
        /// The 3 × 3 intrinsics, column-major (fx, 0, 0, 0, fy, 0, cx, cy, 1).
        public var intrinsics: [Float]
        /// Camera to world, 4 × 4 column-major; world Y up, meters.
        public var cameraTransform: [Float]
        public var depth: String?
        public var confidence: String?

        public init(timestamp: Double, image: String?, imageSize: [Int], intrinsics: [Float], cameraTransform: [Float], depth: String?, confidence: String?) {
            self.timestamp = timestamp
            self.image = image
            self.imageSize = imageSize
            self.intrinsics = intrinsics
            self.cameraTransform = cameraTransform
            self.depth = depth
            self.confidence = confidence
        }
    }

    public init(source: String, depthUnit: Double = FrameRecordingManifest.defaultDepthUnit, frames: [Frame] = []) {
        self.format = Self.currentFormat
        self.source = source
        self.depthUnit = depthUnit
        self.frames = frames
    }

    /// A tenth of a millimeter: 16 bits reach 6.5 m, beyond LiDAR's 5.
    public static let defaultDepthUnit = 0.0001

    public enum ReadError: Error, Sendable, Equatable {
        case unsupportedFormat(Int)
        case badMatrix
        case unreadableFile(String)
    }
}

extension simd_float3x3 {
    var columnMajor: [Float] { [columns.0, columns.1, columns.2].flatMap { [$0.x, $0.y, $0.z] } }
    init?(columnMajor v: [Float]) {
        guard v.count == 9 else { return nil }
        self.init(columns: ([v[0], v[1], v[2]], [v[3], v[4], v[5]], [v[6], v[7], v[8]]))
    }
}

extension simd_float4x4 {
    var columnMajor: [Float] { [columns.0, columns.1, columns.2, columns.3].flatMap { [$0.x, $0.y, $0.z, $0.w] } }
    init?(columnMajor v: [Float]) {
        guard v.count == 16 else { return nil }
        self.init(columns: ([v[0], v[1], v[2], v[3]], [v[4], v[5], v[6], v[7]], [v[8], v[9], v[10], v[11]], [v[12], v[13], v[14], v[15]]))
    }
}

extension DepthMap {
    /// Depth in steps of `unit` meters, for a 16-bit PNG: 0 where there's none, at most 65535.
    public func steps(unit: Double) -> [UInt16] {
        meters.map { m in
            guard m > 0, m.isFinite else { return 0 }
            return UInt16(clamping: max(1, Int((Double(m) / unit).rounded())))
        }
    }

    public init(width: Int, height: Int, steps: [UInt16], unit: Double, confidence: [UInt8]?) {
        self.init(width: width, height: height, meters: steps.map { $0 == 0 ? 0 : Float(Double($0) * unit) }, confidence: confidence)
    }
}

#if canImport(ImageIO)
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

/// Writes a frame recording, one frame at a time, then its manifest. Use it from one thread.
public final class FrameRecordingWriter {
    public let directory: URL
    public private(set) var manifest: FrameRecordingManifest
    private var firstTimestamp: TimeInterval?

    /// Creates `directory` (and its `frames/` folder).
    public init(directory: URL, source: String, depthUnit: Double = FrameRecordingManifest.defaultDepthUnit) throws {
        self.directory = directory
        manifest = FrameRecordingManifest(source: source, depthUnit: depthUnit)
        try FileManager.default.createDirectory(at: directory.appending(path: "frames"), withIntermediateDirectories: true)
    }

    /// Adds a frame. `image` replaces the frame's own image (ARKit's comes as a pixel buffer).
    public func append(_ frame: CameraFrame, image: CGImage? = nil) throws {
        let index = manifest.frames.count
        let stem = "frames/" + String(format: "%06d", index)
        let first = firstTimestamp ?? frame.timestamp
        firstTimestamp = first

        var imagePath: String?
        if let cgImage = image ?? frame.image.flatMap(FrameImageCoding.cgImage) {
            imagePath = try FrameImageCoding.writePhoto(cgImage, to: directory.appending(path: stem)).lastPathComponent
            imagePath = "frames/" + imagePath!
        }
        var depthPath: String?, confidencePath: String?
        if let depth = frame.depth {
            depthPath = stem + "-depth.png"
            try FrameImageCoding.writeGray16(depth.steps(unit: manifest.depthUnit), width: depth.width, height: depth.height, to: directory.appending(path: depthPath!))
            if let confidence = depth.confidence {
                confidencePath = stem + "-confidence.png"
                try FrameImageCoding.writeGray8(confidence, width: depth.width, height: depth.height, to: directory.appending(path: confidencePath!))
            }
        }
        manifest.frames.append(.init(timestamp: frame.timestamp - first, image: imagePath, imageSize: [frame.imageSize.x, frame.imageSize.y],
                                     intrinsics: frame.intrinsics.columnMajor, cameraTransform: frame.cameraTransform.columnMajor,
                                     depth: depthPath, confidence: confidencePath))
    }

    /// Writes `recording.json`; the recording is complete once it's there.
    public func finish() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(manifest).write(to: directory.appending(path: FrameRecordingManifest.fileName), options: .atomic)
    }
}

/// A recording on disk, read a frame at a time (images are decoded when a frame is asked for).
public struct FrameRecording: CameraFrameSource {
    public let directory: URL
    public let manifest: FrameRecordingManifest

    public init(contentsOf directory: URL) throws {
        let data = try Data(contentsOf: directory.appending(path: FrameRecordingManifest.fileName))
        let manifest = try JSONDecoder().decode(FrameRecordingManifest.self, from: data)
        guard manifest.format == FrameRecordingManifest.currentFormat else {
            throw FrameRecordingManifest.ReadError.unsupportedFormat(manifest.format)
        }
        self.directory = directory
        self.manifest = manifest
    }

    public var count: Int { manifest.frames.count }

    public func frame(at index: Int) throws -> CameraFrame {
        try frame(at: index, withImage: true)
    }

    public func frame(at index: Int, withImage: Bool) throws -> CameraFrame {
        let entry = manifest.frames[index]
        guard entry.imageSize.count == 2,
              let intrinsics = simd_float3x3(columnMajor: entry.intrinsics),
              let transform = simd_float4x4(columnMajor: entry.cameraTransform) else {
            throw FrameRecordingManifest.ReadError.badMatrix
        }
        var depth: DepthMap?
        if let path = entry.depth {
            guard let (steps, w, h) = FrameImageCoding.readGray16(directory.appending(path: path)) else {
                throw FrameRecordingManifest.ReadError.unreadableFile(path)
            }
            var confidence: [UInt8]?
            if let path = entry.confidence {
                guard let (values, cw, ch) = FrameImageCoding.readGray8(directory.appending(path: path)), cw == w, ch == h else {
                    throw FrameRecordingManifest.ReadError.unreadableFile(path)
                }
                confidence = values
            }
            depth = DepthMap(width: w, height: h, steps: steps, unit: manifest.depthUnit, confidence: confidence)
        }
        var image: FrameImage?
        if withImage, let path = entry.image {
            guard let decoded = FrameImageCoding.read(directory.appending(path: path)) else {
                throw FrameRecordingManifest.ReadError.unreadableFile(path)
            }
            image = decoded
        }
        return CameraFrame(timestamp: entry.timestamp, imageSize: SIMD2(entry.imageSize[0], entry.imageSize[1]),
                           intrinsics: intrinsics, cameraTransform: transform, depth: depth, image: image)
    }
}

/// Image files for recordings, through ImageIO. Nothing but the pixels is written: no EXIF,
/// no location, no device.
enum FrameImageCoding {
    static var canWriteHEIC: Bool {
        (CGImageDestinationCopyTypeIdentifiers() as? [String] ?? []).contains(UTType.heic.identifier)
    }

    static func cgImage(_ image: FrameImage) -> CGImage? {
        guard let provider = CGDataProvider(data: Data(image.rgba) as CFData) else { return nil }
        return CGImage(width: image.width, height: image.height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: image.width * 4,
                       space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                       provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }

    /// Writes a camera image as HEIC at `stem` + ".heic", or as PNG where this machine can't
    /// encode HEIC (some Macs, sandboxed test runs). Returns the file written.
    static func writePhoto(_ image: CGImage, to stem: URL) throws -> URL {
        if canWriteHEIC {
            let url = stem.appendingPathExtension("heic")
            if (try? write(image, as: .heic, to: url)) != nil { return url }
            try? FileManager.default.removeItem(at: url)
        }
        let url = stem.appendingPathExtension("png")
        try write(image, as: .png, to: url)
        return url
    }

    static func write(_ image: CGImage, as type: UTType, to url: URL) throws {
        guard let destination = CGImageDestinationCreateWithURL(url as CFURL, type.identifier as CFString, 1, nil) else {
            throw FrameRecordingManifest.ReadError.unreadableFile(url.lastPathComponent)
        }
        let options: [CFString: Any] = type == .heic ? [kCGImageDestinationLossyCompressionQuality: 0.9] : [:]
        CGImageDestinationAddImage(destination, image, options as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { throw FrameRecordingManifest.ReadError.unreadableFile(url.lastPathComponent) }
    }

    static func read(_ url: URL) -> FrameImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        let (w, h) = (image.width, image.height)
        var rgba = [UInt8](repeating: 0, count: w * h * 4)
        let drawn = rgba.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(data: buffer.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        return drawn ? FrameImage(width: w, height: h, rgba: rgba) : nil
    }

    static func writeGray16(_ values: [UInt16], width: Int, height: Int, to url: URL) throws {
        let bytes = values.withUnsafeBufferPointer { Data(buffer: $0) }  // host order: little-endian
        guard let provider = CGDataProvider(data: bytes as CFData),
              let image = CGImage(width: width, height: height, bitsPerComponent: 16, bitsPerPixel: 16, bytesPerRow: width * 2,
                                  space: CGColorSpaceCreateDeviceGray(),
                                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue | CGBitmapInfo.byteOrder16Little.rawValue),
                                  provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent) else {
            throw FrameRecordingManifest.ReadError.unreadableFile(url.lastPathComponent)
        }
        try write(image, as: .png, to: url)
    }

    static func writeGray8(_ values: [UInt8], width: Int, height: Int, to url: URL) throws {
        guard let provider = CGDataProvider(data: Data(values) as CFData),
              let image = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: width,
                                  space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue),
                                  provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent) else {
            throw FrameRecordingManifest.ReadError.unreadableFile(url.lastPathComponent)
        }
        try write(image, as: .png, to: url)
    }

    /// The raw grey values, read straight from the decoded pixels (no color conversion).
    static func readGray16(_ url: URL) -> ([UInt16], Int, Int)? {
        guard let image = grayImage(url), image.bitsPerComponent == 16, image.bitsPerPixel == 16,
              let data = image.dataProvider?.data as Data? else { return nil }
        let little = image.bitmapInfo.intersection(.byteOrderMask) == .byteOrder16Little
        var values = [UInt16](repeating: 0, count: image.width * image.height)
        data.withUnsafeBytes { raw in
            for y in 0..<image.height {
                for x in 0..<image.width {
                    let o = y * image.bytesPerRow + x * 2
                    let (a, b) = (UInt16(raw[o]), UInt16(raw[o + 1]))
                    values[y * image.width + x] = little ? a | b << 8 : a << 8 | b
                }
            }
        }
        return (values, image.width, image.height)
    }

    static func readGray8(_ url: URL) -> ([UInt8], Int, Int)? {
        guard let image = grayImage(url), image.bitsPerComponent == 8, image.bitsPerPixel == 8,
              let data = image.dataProvider?.data as Data? else { return nil }
        var values = [UInt8](repeating: 0, count: image.width * image.height)
        data.withUnsafeBytes { raw in
            for y in 0..<image.height {
                for x in 0..<image.width { values[y * image.width + x] = raw[y * image.bytesPerRow + x] }
            }
        }
        return (values, image.width, image.height)
    }

    private static func grayImage(_ url: URL) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
              image.colorSpace?.model == .monochrome else { return nil }
        return image
    }
}
#endif
