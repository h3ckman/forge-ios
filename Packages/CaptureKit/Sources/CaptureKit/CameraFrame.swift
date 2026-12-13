// SPDX-License-Identifier: MPL-2.0
import Foundation
import simd

/// A depth map as ARKit gives it: meters per pixel, row-major, covering the same view as the
/// camera image at a lower resolution, with a confidence per pixel.
public struct DepthMap: Sendable, Equatable {
    public var width: Int
    public var height: Int
    /// Meters, row-major; 0 or not finite where there's no depth.
    public var meters: [Float]
    /// `DepthConfidence` raw values (0 low, 1 medium, 2 high), row-major; `nil` when unknown.
    public var confidence: [UInt8]?

    public init(width: Int, height: Int, meters: [Float], confidence: [UInt8]? = nil) {
        precondition(meters.count == width * height, "a depth value per pixel")
        precondition(confidence.map { $0.count == width * height } ?? true, "a confidence per pixel")
        self.width = width
        self.height = height
        self.meters = meters
        self.confidence = confidence
    }

    /// The pixel under a point in normalized image coordinates (0…1, y down), clamped to the edges,
    /// the way the live camera samples ARKit's depth.
    public func pixel(atNormalized point: SIMD2<Double>) -> (x: Int, y: Int) {
        (min(width - 1, max(0, Int(point.x * Double(width)))),
         min(height - 1, max(0, Int(point.y * Double(height)))))
    }

    /// The depth and confidence under a normalized point; `nil` where there's no depth.
    public func sample(atNormalized point: SIMD2<Double>) -> (meters: Float, confidence: DepthConfidence)? {
        let (x, y) = pixel(atNormalized: point)
        let value = meters[y * width + x]
        guard value > 0, value.isFinite else { return nil }
        let level = confidence.flatMap { DepthConfidence(rawValue: Int($0[y * width + x])) } ?? .low
        return (value, level)
    }
}

/// A camera image as 8-bit RGBA pixels, row-major, in the sensor's orientation.
public struct FrameImage: Sendable, Equatable {
    public var width: Int
    public var height: Int
    public var rgba: [UInt8]

    public init(width: Int, height: Int, rgba: [UInt8]) {
        precondition(rgba.count == width * height * 4, "four bytes per pixel")
        self.width = width
        self.height = height
        self.rgba = rgba
    }
}

/// One camera frame with everything needed to place what it sees in the world: what ARKit's
/// `ARFrame` carries, without ARKit, so frames can come from a recording or from code.
public struct CameraFrame: Sendable, Equatable {
    /// Seconds, from the frame source's own clock.
    public var timestamp: TimeInterval
    /// The camera image's resolution, which `intrinsics` refer to.
    public var imageSize: SIMD2<Int>
    /// The camera's intrinsics for `imageSize` (column-major, as ARKit gives them).
    public var intrinsics: simd_float3x3
    /// Camera to world. The camera looks along its −Z with +Y up; the world is Y up, meters.
    public var cameraTransform: simd_float4x4
    public var depth: DepthMap?
    public var image: FrameImage?

    public init(timestamp: TimeInterval, imageSize: SIMD2<Int>, intrinsics: simd_float3x3, cameraTransform: simd_float4x4, depth: DepthMap? = nil, image: FrameImage? = nil) {
        self.timestamp = timestamp
        self.imageSize = imageSize
        self.intrinsics = intrinsics
        self.cameraTransform = cameraTransform
        self.depth = depth
        self.image = image
    }

    /// The point under a normalized image point (0…1, y down), from this frame's depth,
    /// unprojected as the live camera does (`Measuring.unproject`).
    public func depthPoint(atNormalizedImage point: SIMD2<Double>) -> DepthPoint? {
        guard (0...1).contains(point.x), (0...1).contains(point.y),
              let (meters, confidence) = depth?.sample(atNormalized: point) else { return nil }
        let pixel = SIMD2<Float>(Float(point.x * Double(imageSize.x)), Float(point.y * Double(imageSize.y)))
        let world = Measuring.unproject(pixel: pixel, depth: meters, intrinsics: intrinsics, cameraTransform: cameraTransform)
        return DepthPoint(world: world, cameraDistance: meters, confidence: confidence)
    }

    /// The camera's position in the world.
    public var cameraPosition: SIMD3<Float> {
        let p = cameraTransform.columns.3
        return SIMD3(p.x, p.y, p.z)
    }

    /// Meters to what's in the middle of the image.
    public var centerDistance: Float? { depth?.sample(atNormalized: [0.5, 0.5])?.meters }
}

/// How a frame's landscape sensor image is shown in a portrait view: turned a quarter turn
/// clockwise and filling the view (cropped, centered), as the camera preview shows it.
public enum FrameDisplay {
    /// The normalized image point (0…1, y down) under `viewPoint`, or `nil` outside the image.
    public static func normalizedImagePoint(forView viewPoint: CGPoint, viewSize: CGSize, imageSize: SIMD2<Int>) -> SIMD2<Double>? {
        let shownWidth = Double(imageSize.y), shownHeight = Double(imageSize.x)  // turned a quarter
        guard viewSize.width > 0, viewSize.height > 0, shownWidth > 0, shownHeight > 0 else { return nil }
        let scale = max(Double(viewSize.width) / shownWidth, Double(viewSize.height) / shownHeight)
        let rx = (Double(viewPoint.x) - (Double(viewSize.width) - shownWidth * scale) / 2) / scale
        let ry = (Double(viewPoint.y) - (Double(viewSize.height) - shownHeight * scale) / 2) / scale
        // Turned clockwise: the shown image's x runs up the sensor image, its y along it.
        let point = SIMD2(ry / shownHeight, 1 - rx / shownWidth)
        guard (0...1).contains(point.x), (0...1).contains(point.y) else { return nil }
        return point
    }

    /// The size the image takes when shown upright at one point per pixel.
    public static func shownSize(imageSize: SIMD2<Int>) -> CGSize {
        CGSize(width: imageSize.y, height: imageSize.x)
    }
}
