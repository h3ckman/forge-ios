// SPDX-License-Identifier: MPL-2.0
import Foundation
import simd

/// How sure the depth sensor is about one depth value (ARKit's `ARConfidenceLevel`).
public enum DepthConfidence: Int, Sendable, Comparable {
    case low, medium, high
    public static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }
}

/// A point the person picked on the camera view, placed in the world from LiDAR depth.
public struct DepthPoint: Sendable, Equatable {
    /// Meters, in ARKit's world space (Y up).
    public var world: SIMD3<Float>
    /// How far the camera was from the point, in meters.
    public var cameraDistance: Float
    public var confidence: DepthConfidence

    public init(world: SIMD3<Float>, cameraDistance: Float, confidence: DepthConfidence) {
        self.world = world
        self.cameraDistance = cameraDistance
        self.confidence = confidence
    }
}

/// A distance between two points, in millimeters, with the tolerance it can honestly claim.
public struct LiDARMeasurement: Sendable, Equatable {
    public var valueMM: Double
    public var toleranceMM: Double

    public init(_ a: DepthPoint, _ b: DepthPoint) {
        valueMM = (Double(simd_distance(a.world, b.world)) * 1000 * 10).rounded() / 10
        toleranceMM = Measuring.lidarToleranceMM(
            cameraDistance: (a.cameraDistance + b.cameraDistance) / 2,
            confidence: min(a.confidence, b.confidence)
        )
    }
}

public enum Measuring {
    /// The world position of a camera-image pixel at `depth` meters.
    /// - Parameters:
    ///   - pixel: in the captured image's pixels (landscape sensor orientation, y down).
    ///   - intrinsics: the camera's intrinsics for that image size (ARKit, column-major).
    ///   - cameraTransform: camera to world; the camera looks along its −Z with +Y up.
    public static func unproject(pixel: SIMD2<Float>, depth: Float, intrinsics: simd_float3x3, cameraTransform: simd_float4x4) -> SIMD3<Float> {
        let fx = intrinsics[0][0], fy = intrinsics[1][1]
        let cx = intrinsics[2][0], cy = intrinsics[2][1]
        let x = (pixel.x - cx) * depth / fx
        let y = (pixel.y - cy) * depth / fy
        let world = cameraTransform * SIMD4<Float>(x, -y, -depth, 1)
        return SIMD3(world.x, world.y, world.z)
    }

    /// The ± tolerance, in whole millimeters, for a length measured between two LiDAR points:
    /// 5 mm plus 1 % of the distance from the camera, doubled when either point's depth isn't
    /// high-confidence. Deliberately wide: published tests of iPhone and iPad LiDAR find errors
    /// around a centimeter at arm's length, and a tolerance that's too wide is honest where one
    /// too narrow isn't (forge D-45). forge `scanning.md` spike S2 measures the real figure.
    public static func lidarToleranceMM(cameraDistance: Float, confidence: DepthConfidence) -> Double {
        var tolerance = 5 + 10 * Double(max(0, cameraDistance))
        if confidence < .high { tolerance *= 2 }
        return ((tolerance * 100).rounded() / 100).rounded(.up)  // float noise shouldn't add a millimeter
    }

    /// Past this share of the value, a reading can't tell a part that fits from one that
    /// doesn't: ±10 mm on 23.7 mm says little more than "a few centimeters". Small parts sit
    /// here with LiDAR at any distance, since its tolerance never drops below 5 mm.
    public static let maximumRelativeTolerance = 0.2

    /// Whether a reading's tolerance is too wide for its value to be worth using.
    public static func isTooUncertain(valueMM: Double, toleranceMM: Double?) -> Bool {
        guard let toleranceMM, valueMM > 0 else { return false }
        return toleranceMM > valueMM * maximumRelativeTolerance
    }
}

/// Which directions around the object photos were taken from, in twelve 30° sectors about
/// the vertical axis through `center`.
public struct AngleCoverage: Sendable, Equatable {
    public static let sectorCount = 12
    public private(set) var center: SIMD3<Float>?
    public private(set) var sectors: Set<Int> = []

    public init(center: SIMD3<Float>? = nil) { self.center = center }

    public mutating func setCenter(_ point: SIMD3<Float>) {
        center = point
        sectors = []
    }

    /// Records a photo taken from `cameraPosition` (world, Y up).
    public mutating func add(cameraPosition: SIMD3<Float>) {
        guard let center else { return }
        let d = cameraPosition - center
        guard d.x * d.x + d.z * d.z > 1e-6 else { return }  // straight above: no direction
        var angle = atan2(d.z, d.x)
        if angle < 0 { angle += 2 * .pi }
        sectors.insert(Int(angle / (2 * .pi) * Float(Self.sectorCount)) % Self.sectorCount)
    }

    /// 0…1: the share of directions covered.
    public var fraction: Double { Double(sectors.count) / Double(Self.sectorCount) }
}

/// How bright the scene is, from ARKit's light estimate or the camera's ISO.
public enum LightLevel: Sendable, Equatable {
    case dark, dim, good

    /// From ARKit's ambient intensity, in lumens (1000 is a well-lit scene).
    public init(ambientIntensity lumens: Double) {
        self = lumens < 250 ? .dark : lumens < 500 ? .dim : .good
    }

    /// From the camera's current ISO as a share of its maximum: auto exposure raises ISO as
    /// light drops.
    public init(isoFraction: Double) {
        self = isoFraction > 0.6 ? .dark : isoFraction > 0.3 ? .dim : .good
    }
}

/// Something to fix before or while taking photos. The app words them.
public enum CaptureHint: Hashable, Sendable {
    case moreLight
    case moveCloser
    case moveBack
    case holdSteady
    /// Photos from `missing` more directions would cover the object all round.
    case moreAngles(missing: Int)
}

/// What the camera knows about the scene right now.
public struct CaptureConditions: Sendable, Equatable {
    public enum Tracking: Sendable, Equatable { case normal, limited, unavailable }

    public var light: LightLevel?
    /// Meters from the camera to what's in the middle of the view (LiDAR only).
    public var centerDistance: Float?
    public var tracking: Tracking = .unavailable
    public var coverage = AngleCoverage()
    public var photoCount = 0
    /// How hard the phone is working; its hint (`pressure.hint`) goes before `hints`.
    public var pressure = CameraPressure.nominal

    /// Closer than this, LiDAR depth gets unreliable.
    public static let nearestDistance: Float = 0.15
    /// Farther than this, a hand-sized part is too few pixels for detail.
    public static let farthestDistance: Float = 1.2

    public init(light: LightLevel? = nil, centerDistance: Float? = nil, tracking: Tracking = .unavailable, coverage: AngleCoverage = AngleCoverage(), photoCount: Int = 0) {
        self.light = light
        self.centerDistance = centerDistance
        self.tracking = tracking
        self.coverage = coverage
        self.photoCount = photoCount
    }

    /// The hints worth showing now, most important first. Empty when all is well.
    public var hints: [CaptureHint] {
        var hints: [CaptureHint] = []
        if light == .dark { hints.append(.moreLight) }
        if let d = centerDistance {
            if d < Self.nearestDistance { hints.append(.moveBack) }
            if d > Self.farthestDistance { hints.append(.moveCloser) }
        }
        if tracking == .limited { hints.append(.holdSteady) }
        if photoCount > 0, coverage.center != nil, coverage.fraction < 0.5 {
            hints.append(.moreAngles(missing: AngleCoverage.sectorCount / 2 - coverage.sectors.count))
        }
        return hints
    }
}
