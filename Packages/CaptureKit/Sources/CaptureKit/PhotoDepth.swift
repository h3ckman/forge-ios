// SPDX-License-Identifier: MPL-2.0
import CoreGraphics
import Foundation
import ImageIO
import simd
import UniformTypeIdentifiers

/// The depth kept with a photo taken in Part (ARKit): a 16-bit grayscale PNG of the depth map
/// in millimeters (0 where there's none) and a JSON file with the camera's intrinsics, both in
/// the capture's `depth/` under the photo's name (`photos/photo-001.heic` → `depth/photo-001.png`,
/// `depth/photo-001.json`; `spec/capture.schema.json`'s `depth`). Not in `photos/`, which
/// `PhotogrammetrySession` reads whole as images. Scan's photos carry their depth inside the
/// HEIC instead, as Object Capture's do (docs/plans/create-camera.md, E3).
///
/// Millimeters in 16 bits reach 65 m in 1 mm steps; LiDAR reads to about 5 m, to ±5 mm at best.
public struct PhotoDepth: Sendable, Equatable {
    /// The depth map, in the sensor's orientation like the camera image it covers.
    public var map: DepthMap
    /// The camera image's resolution, which `intrinsics` refer to.
    public var imageSize: SIMD2<Int>
    /// Column-major, in pixels of the camera image (ARKit's `camera.intrinsics`).
    public var intrinsics: simd_float3x3
    /// Camera to world, when the engine tracks the camera.
    public var cameraTransform: simd_float4x4?
    /// How the photo's pixels are turned from the sensor image (EXIF orientation, 1 = as is).
    public var photoOrientation: Int
    /// Whether the depth is from the photo's own frame; `false` when the high-resolution still
    /// came without depth and the latest regular frame's was kept (device check D1).
    public var sameFrame: Bool

    public init(map: DepthMap, imageSize: SIMD2<Int>, intrinsics: simd_float3x3,
                cameraTransform: simd_float4x4? = nil, photoOrientation: Int = 1, sameFrame: Bool = true) {
        self.map = map
        self.imageSize = imageSize
        self.intrinsics = intrinsics
        self.cameraTransform = cameraTransform
        self.photoOrientation = photoOrientation
        self.sameFrame = sameFrame
    }

    /// The depth of `frame` as a photo of it would keep it; `nil` when the frame has no depth.
    public init?(frame: CameraFrame, photoOrientation: Int = 1, sameFrame: Bool = true) {
        guard let depth = frame.depth else { return nil }
        self.init(map: depth, imageSize: frame.imageSize, intrinsics: frame.intrinsics,
                  cameraTransform: frame.cameraTransform, photoOrientation: photoOrientation, sameFrame: sameFrame)
    }

    public enum Failure: Error, Equatable, Sendable {
        case couldNotEncode
        /// Not a 16-bit grayscale PNG, or its size doesn't match the intrinsics file.
        case notADepthMap
    }

    /// The capture's folder for depth files, beside `photos/`.
    public static let folder = "depth"

    /// `depth/photo-001.png` and `depth/photo-001.json` for `photos/photo-001.heic`.
    public static func files(forPhoto photo: String) -> (map: String, intrinsics: String) {
        let name = ((photo as NSString).lastPathComponent as NSString).deletingPathExtension
        return ("\(folder)/\(name).png", "\(folder)/\(name).json")
    }

    /// Writes the two files for `photo` (its path relative to `captureFolder`, e.g.
    /// `photos/photo-001.heic`) and returns their relative paths, for the capture's record.
    @discardableResult
    public func write(forPhoto photo: String, in captureFolder: URL) throws -> (map: String, intrinsics: String) {
        let files = Self.files(forPhoto: photo)
        try FileManager.default.createDirectory(at: captureFolder.appendingPathComponent(Self.folder, isDirectory: true),
                                                withIntermediateDirectories: true)
        try pngData().write(to: captureFolder.appendingPathComponent(files.map), options: .atomic)
        try intrinsicsJSON().write(to: captureFolder.appendingPathComponent(files.intrinsics), options: .atomic)
        return files
    }

    // MARK: Millimeters

    /// Meters to the PNG's millimeters: rounded, 0 for no depth, at most 65 535.
    public static func millimeters(_ meters: Float) -> UInt16 {
        guard meters.isFinite, meters > 0 else { return 0 }
        return UInt16(min(65_535, (meters * 1000).rounded()))
    }

    // MARK: Writing

    /// The depth map as a 16-bit grayscale PNG of millimeters.
    public func pngData() throws -> Data {
        var bigEndian = map.meters.map { Self.millimeters($0).bigEndian }
        let bytesPerRow = map.width * 2
        guard let provider = CGDataProvider(data: Data(bytes: &bigEndian, count: bigEndian.count * 2) as CFData),
              let image = CGImage(width: map.width, height: map.height, bitsPerComponent: 16, bitsPerPixel: 16,
                                  bytesPerRow: bytesPerRow, space: CGColorSpaceCreateDeviceGray(),
                                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue | CGBitmapInfo.byteOrder16Big.rawValue),
                                  provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
        else { throw Failure.couldNotEncode }
        let out = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(out, UTType.png.identifier as CFString, 1, nil) else {
            throw Failure.couldNotEncode
        }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { throw Failure.couldNotEncode }
        return out as Data
    }

    /// The intrinsics file's contents (`spec/capture.schema.json` › `$defs.depthIntrinsics`).
    public func intrinsicsJSON() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(IntrinsicsFile(self))
    }

    // MARK: Depth inside a photo

    /// The size of the depth (or disparity) map stored inside an image file as auxiliary data,
    /// as AVFoundation's HEICs carry it; `nil` when the photo has none.
    public static func embeddedDepthSize(in photo: Data) -> (width: Int, height: Int)? {
        guard let source = CGImageSourceCreateWithData(photo as CFData, nil), CGImageSourceGetCount(source) > 0 else { return nil }
        let index = CGImageSourceGetPrimaryImageIndex(source)
        for type in [kCGImageAuxiliaryDataTypeDepth, kCGImageAuxiliaryDataTypeDisparity] {
            guard let info = CGImageSourceCopyAuxiliaryDataInfoAtIndex(source, index, type) as? [CFString: Any],
                  let description = info[kCGImageAuxiliaryDataInfoDataDescription] as? [CFString: Any],
                  let width = (description[kCGImagePropertyWidth] as? NSNumber)?.intValue,
                  let height = (description[kCGImagePropertyHeight] as? NSNumber)?.intValue,
                  width > 0, height > 0 else { continue }
            return (width, height)
        }
        return nil
    }

    // MARK: Reading

    /// Reads the two files back. Confidence isn't kept, so the map's is `nil`.
    public static func read(png: Data, intrinsics json: Data) throws -> PhotoDepth {
        let file = try JSONDecoder().decode(IntrinsicsFile.self, from: json)
        guard let source = CGImageSourceCreateWithData(png as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
              image.bitsPerComponent == 16, image.bitsPerPixel == 16,
              image.width == file.depthWidth, image.height == file.depthHeight,
              let data = image.dataProvider?.data as Data? else { throw Failure.notADepthMap }
        let little = image.bitmapInfo.contains(.byteOrder16Little)
        let rowBytes = image.bytesPerRow
        var meters = [Float](repeating: 0, count: image.width * image.height)
        data.withUnsafeBytes { raw in
            for y in 0..<image.height {
                for x in 0..<image.width {
                    let offset = y * rowBytes + x * 2
                    let a = UInt16(raw[offset]), b = UInt16(raw[offset + 1])
                    let mm = little ? (b << 8 | a) : (a << 8 | b)
                    meters[y * image.width + x] = Float(mm) / 1000
                }
            }
        }
        return PhotoDepth(map: DepthMap(width: image.width, height: image.height, meters: meters),
                          imageSize: [file.imageWidth, file.imageHeight], intrinsics: file.matrix,
                          cameraTransform: file.transform, photoOrientation: file.photoOrientation,
                          sameFrame: file.sameFrame)
    }
}

/// The JSON beside a depth PNG. Keys and meaning in `spec/capture.schema.json` › `$defs.depthIntrinsics`.
struct IntrinsicsFile: Codable, Equatable {
    var format = 1
    var depthUnit = "mm"
    var depthWidth: Int
    var depthHeight: Int
    var imageWidth: Int
    var imageHeight: Int
    var fx: Float
    var fy: Float
    var cx: Float
    var cy: Float
    /// Camera to world, 16 numbers column by column; the world is Y up, meters.
    var cameraTransform: [Float]?
    var photoOrientation: Int
    var sameFrame: Bool

    init(_ depth: PhotoDepth) {
        depthWidth = depth.map.width
        depthHeight = depth.map.height
        imageWidth = depth.imageSize.x
        imageHeight = depth.imageSize.y
        fx = depth.intrinsics[0][0]
        fy = depth.intrinsics[1][1]
        cx = depth.intrinsics[2][0]
        cy = depth.intrinsics[2][1]
        cameraTransform = depth.cameraTransform.map { m in (0..<4).flatMap { c in (0..<4).map { r in m[c][r] } } }
        photoOrientation = depth.photoOrientation
        sameFrame = depth.sameFrame
    }

    var matrix: simd_float3x3 {
        simd_float3x3(columns: ([fx, 0, 0], [0, fy, 0], [cx, cy, 1]))
    }

    var transform: simd_float4x4? {
        guard let values = cameraTransform, values.count == 16 else { return nil }
        return simd_float4x4(columns: (
            SIMD4(values[0], values[1], values[2], values[3]),
            SIMD4(values[4], values[5], values[6], values[7]),
            SIMD4(values[8], values[9], values[10], values[11]),
            SIMD4(values[12], values[13], values[14], values[15])))
    }
}
