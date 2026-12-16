// SPDX-License-Identifier: MPL-2.0
//
// Licensed MPL-2.0 (not the package's AGPL) so SlicerKit's GCodeKitUI can reuse it and the
// plate canvas and the G-code preview move the same way. Foundation and simd only.
// Conventions: forge-ios docs/features/workspace.md, "Camera".
import Foundation
import simd

/// A ray in world space (mm, Z-up).
public struct Ray: Sendable, Hashable {
    public var origin: SIMD3<Double>
    /// Unit length.
    public var direction: SIMD3<Double>

    public init(origin: SIMD3<Double>, direction: SIMD3<Double>) {
        self.origin = origin
        self.direction = simd_normalize(direction)
    }

    public func point(at t: Double) -> SIMD3<Double> { origin + direction * t }

    /// Where the ray meets the plane through `point` with normal `normal`, if it does (ahead).
    public func intersectPlane(point: SIMD3<Double>, normal: SIMD3<Double>) -> SIMD3<Double>? {
        let denom = simd_dot(normal, direction)
        guard abs(denom) > 1e-9 else { return nil }
        let t = simd_dot(normal, point - origin) / denom
        return t > 0 ? self.point(at: t) : nil
    }
}

/// A turntable camera for a printer's build volume, in printer coordinates: millimeters,
/// Z-up, origin at the bed's front-left corner. No roll, ever.
///
/// - `yaw`: radians about +Z; 0 looks from the front (camera on −Y, looking toward +Y).
/// - `pitch`: radians above the bed plane.
/// - `distance`: from `target` to the eye, mm.
public struct OrbitCamera: Sendable, Hashable {
    public var target: SIMD3<Double>
    public var yaw: Double
    public var pitch: Double
    public var distance: Double
    /// Vertical field of view, radians.
    public var verticalFOV: Double = 40 * .pi / 180
    public var minDistance: Double = 20
    public var maxDistance: Double = 4000

    public static let minPitch = -85 * Double.pi / 180
    public static let maxPitch = 89 * Double.pi / 180
    /// Degrees of orbit per point of drag.
    public static let orbitDegreesPerPoint = 0.4
    /// Distance factor per scroll-wheel notch or ⌘+/⌘−.
    public static let zoomStep = 1.15

    public init(target: SIMD3<Double>, yaw: Double, pitch: Double, distance: Double) {
        self.target = target
        self.yaw = yaw
        self.pitch = pitch
        self.distance = distance
    }

    /// The home view for a build volume (min/max corners): from the front, 30° above the bed,
    /// looking at the bed's center a quarter of the way up, far enough to see the whole volume
    /// with a 10% margin in a viewport of `aspect` (width / height).
    public static func home(volumeMin: SIMD3<Double>, volumeMax: SIMD3<Double>, aspect: Double = 1) -> OrbitCamera {
        let size = volumeMax - volumeMin
        let center = (volumeMin + volumeMax) / 2
        var camera = OrbitCamera(target: [center.x, center.y, volumeMin.z + size.z * 0.25], yaw: 0, pitch: 30 * .pi / 180, distance: 1)
        let radius = simd_length(size) / 2
        let halfV = camera.verticalFOV / 2
        let halfH = atan(tan(halfV) * max(aspect, 0.1))
        camera.distance = radius * 1.1 / sin(min(halfV, halfH))
        camera.maxDistance = camera.distance * 4
        camera.minDistance = 20
        return camera
    }

    // MARK: Frame

    /// Unit vector from the target toward the eye.
    public var backward: SIMD3<Double> {
        SIMD3(sin(yaw) * cos(pitch), -cos(yaw) * cos(pitch), sin(pitch))
    }

    public var eye: SIMD3<Double> { target + backward * distance }
    public var forward: SIMD3<Double> { -backward }
    public var right: SIMD3<Double> { SIMD3(cos(yaw), sin(yaw), 0) }
    public var up: SIMD3<Double> { simd_cross(right, forward) }

    /// Near and far planes, mm.
    public var near: Double { 1 }
    public var far: Double { maxDistance * 5 }

    // MARK: Screen ↔ world (viewport in points, origin top-left, y down)

    /// Where a world point lands in a viewport of `size` points, and its depth along the view
    /// direction (mm); nil when it's behind the eye.
    public func project(_ p: SIMD3<Double>, viewport size: CGSize) -> (point: CGPoint, depth: Double)? {
        let v = p - eye
        let z = simd_dot(v, forward)
        guard z > 1e-6, size.height > 0 else { return nil }
        let f = 1 / tan(verticalFOV / 2)
        let aspect = Double(size.width / size.height)
        let ndcX = simd_dot(v, right) * f / (z * aspect)
        let ndcY = simd_dot(v, up) * f / z
        return (CGPoint(x: (ndcX + 1) / 2 * Double(size.width), y: (1 - ndcY) / 2 * Double(size.height)), z)
    }

    /// The ray through a point of the viewport.
    public func ray(through point: CGPoint, viewport size: CGSize) -> Ray {
        let aspect = Double(size.width / max(size.height, 1))
        let t = tan(verticalFOV / 2)
        let ndcX = Double(point.x / max(size.width, 1)) * 2 - 1
        let ndcY = 1 - Double(point.y / max(size.height, 1)) * 2
        let d = forward + right * (ndcX * t * aspect) + up * (ndcY * t)
        return Ray(origin: eye, direction: d)
    }

    /// World millimeters per screen point at `depth` mm in front of the eye.
    public func worldPerPoint(atDepth depth: Double, viewportHeight: Double) -> Double {
        2 * depth * tan(verticalFOV / 2) / max(viewportHeight, 1)
    }

    // MARK: Moving the camera

    /// Turntable orbit from a drag of (dx, dy) points. The model follows the finger: drag right
    /// turns it right, drag down tilts its top toward you (the eye goes up).
    public mutating func orbit(dx: Double, dy: Double) {
        let rate = Self.orbitDegreesPerPoint * .pi / 180
        yaw = Self.wrap(yaw - dx * rate)
        pitch = min(Self.maxPitch, max(Self.minPitch, pitch + dy * rate))
    }

    /// Orbit by angles in radians (keyboard: ⌥ + arrows, 15° per press).
    public mutating func orbit(yaw dYaw: Double, pitch dPitch: Double) {
        yaw = Self.wrap(yaw + dYaw)
        pitch = min(Self.maxPitch, max(Self.minPitch, pitch + dPitch))
    }

    /// Pans so the content under the fingers moves with them, by (dx, dy) points.
    public mutating func pan(dx: Double, dy: Double, viewportHeight: Double) {
        let k = worldPerPoint(atDepth: distance, viewportHeight: viewportHeight)
        target += -right * (dx * k) + up * (dy * k)
    }

    /// Dollies toward the target: factor > 1 zooms in (pinch out), < 1 zooms out.
    public mutating func zoom(by factor: Double) {
        guard factor > 0, factor.isFinite else { return }
        distance = min(maxDistance, max(minDistance, distance / factor))
    }

    /// The camera moved toward `other` by `t` (0…1), for animated resets.
    public func interpolated(to other: OrbitCamera, t: Double) -> OrbitCamera {
        var c = self
        c.target = simd_mix(target, other.target, SIMD3(repeating: t))
        var dYaw = Self.wrap(other.yaw - yaw)
        if dYaw > .pi { dYaw -= 2 * .pi }
        c.yaw = Self.wrap(yaw + dYaw * t)
        c.pitch = pitch + (other.pitch - pitch) * t
        c.distance = distance * pow(other.distance / distance, t)
        return c
    }

    /// Wraps an angle to 0 ..< 2π.
    static func wrap(_ a: Double) -> Double {
        let r = a.truncatingRemainder(dividingBy: 2 * .pi)
        return r < 0 ? r + 2 * .pi : r
    }
}
