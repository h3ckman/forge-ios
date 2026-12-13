// SPDX-License-Identifier: MPL-2.0
import Foundation
import simd

/// Camera frames made by code: a box of known size on a table, seen by a camera circling it.
/// Every frame's depth, image, intrinsics and pose are exact, so tests and previews have
/// something with a right answer before any recording exists.
public enum SyntheticFrames {
    /// The box's width (x), height (y) and depth (z), in meters. It stands on the table (y = 0),
    /// centered on the world origin.
    public static let boxSize = SIMD3<Float>(0.084, 0.078, 0.045)

    /// The camera image: 512 × 384 with a 400 px focal length (about a 65° view across).
    public static let imageSize = SIMD2<Int>(512, 384)
    public static let intrinsics = simd_float3x3(columns: ([400, 0, 0], [0, 400, 0], [256, 192, 1]))
    /// ARKit's depth resolution, half the image here.
    public static let depthSize = SIMD2<Int>(256, 192)

    /// The camera circles the box this far out (meters) and this high, looking at its middle.
    public static let orbitRadius: Float = 0.35
    public static let orbitHeight: Float = 0.2

    /// `count` frames a full circle round the box, ten a second. The first looks at the box's
    /// front (+Z) from straight in front of it.
    public static func orbit(count: Int = 12, withImages: Bool = true) -> [CameraFrame] {
        (0..<count).map { frame(at: Float($0) / Float(max(count, 1)) * 2 * .pi, timestamp: Double($0) / 10, withImage: withImages) }
    }

    /// One frame from `angle` radians round the vertical axis (0: in front, on +Z).
    public static func frame(at angle: Float, timestamp: TimeInterval = 0, withImage: Bool = true) -> CameraFrame {
        let eye = SIMD3<Float>(orbitRadius * sin(angle), orbitHeight, orbitRadius * cos(angle))
        let transform = lookAt(eye: eye, target: [0, boxSize.y / 2, 0])
        let depth = renderDepth(transform: transform)
        return CameraFrame(timestamp: timestamp, imageSize: imageSize, intrinsics: intrinsics, cameraTransform: transform,
                           depth: depth, image: withImage ? renderImage(transform: transform) : nil)
    }

    /// Camera to world for a camera at `eye` looking at `target`, upright (+Y up).
    public static func lookAt(eye: SIMD3<Float>, target: SIMD3<Float>) -> simd_float4x4 {
        let forward = simd_normalize(target - eye)
        let right = simd_normalize(simd_cross(forward, [0, 1, 0]))
        let up = simd_cross(right, forward)
        return simd_float4x4(columns: (SIMD4(right, 0), SIMD4(up, 0), SIMD4(-forward, 0), SIMD4(eye, 1)))
    }

    // MARK: Ray casting

    struct Hit { var depth: Float; var point: SIMD3<Float>; var normal: SIMD3<Float>; var onBox: Bool }

    /// Farther than this, the depth sensor sees nothing.
    static let maximumDepth: Float = 5

    /// What the ray through image pixel (x, y) (in `imageSize` pixels) hits first.
    static func cast(pixelX x: Float, y: Float, transform: simd_float4x4) -> Hit? {
        // In camera space, one unit along −Z: depth is the distance along the camera's axis.
        let cameraDirection = SIMD3<Float>((x - intrinsics[2][0]) / intrinsics[0][0], -(y - intrinsics[2][1]) / intrinsics[1][1], -1)
        let d4 = transform * SIMD4(cameraDirection, 0)
        let direction = SIMD3(d4.x, d4.y, d4.z)
        let origin = SIMD3(transform.columns.3.x, transform.columns.3.y, transform.columns.3.z)

        var best: Hit?
        if let t = rayBox(origin: origin, direction: direction) {
            let p = origin + t * direction
            best = Hit(depth: t, point: p, normal: boxNormal(at: p), onBox: true)
        }
        if direction.y < 0 {
            let t = -origin.y / direction.y
            if t > 0, t < (best?.depth ?? .infinity) {
                best = Hit(depth: t, point: origin + t * direction, normal: [0, 1, 0], onBox: false)
            }
        }
        guard let best, best.depth <= maximumDepth else { return nil }
        return best
    }

    static func rayBox(origin: SIMD3<Float>, direction: SIMD3<Float>) -> Float? {
        let low = SIMD3<Float>(-boxSize.x / 2, 0, -boxSize.z / 2), high = SIMD3<Float>(boxSize.x / 2, boxSize.y, boxSize.z / 2)
        var near: Float = 0, far: Float = .infinity
        for axis in 0..<3 {
            if abs(direction[axis]) < 1e-9 {
                if origin[axis] < low[axis] || origin[axis] > high[axis] { return nil }
                continue
            }
            var t0 = (low[axis] - origin[axis]) / direction[axis], t1 = (high[axis] - origin[axis]) / direction[axis]
            if t0 > t1 { swap(&t0, &t1) }
            near = max(near, t0)
            far = min(far, t1)
            if near > far { return nil }
        }
        return near > 0 ? near : nil
    }

    static func boxNormal(at p: SIMD3<Float>) -> SIMD3<Float> {
        let half = SIMD3<Float>(boxSize.x / 2, boxSize.y / 2, boxSize.z / 2)
        let local = (p - [0, half.y, 0]) / half  // −1…1 on each axis
        let a = abs(local)
        if a.x >= a.y, a.x >= a.z { return [local.x > 0 ? 1 : -1, 0, 0] }
        if a.y >= a.z { return [0, local.y > 0 ? 1 : -1, 0] }
        return [0, 0, local.z > 0 ? 1 : -1]
    }

    static func renderDepth(transform: simd_float4x4) -> DepthMap {
        let (w, h) = (depthSize.x, depthSize.y)
        let sx = Float(imageSize.x) / Float(w), sy = Float(imageSize.y) / Float(h)
        var meters = [Float](repeating: 0, count: w * h)
        var confidence = [UInt8](repeating: 0, count: w * h)
        for y in 0..<h {
            for x in 0..<w {
                // The depth pixel's center, in image pixels.
                guard let hit = cast(pixelX: (Float(x) + 0.5) * sx, y: (Float(y) + 0.5) * sy, transform: transform) else { continue }
                meters[y * w + x] = hit.depth
                confidence[y * w + x] = UInt8(hit.depth < 1.5 ? DepthConfidence.high.rawValue : hit.depth < 3 ? DepthConfidence.medium.rawValue : DepthConfidence.low.rawValue)
            }
        }
        return DepthMap(width: w, height: h, meters: meters, confidence: confidence)
    }

    /// A grey checked table (2 cm squares) and an orange box lit from above and in front.
    static func renderImage(transform: simd_float4x4) -> FrameImage {
        let (w, h) = (imageSize.x, imageSize.y)
        var rgba = [UInt8](repeating: 255, count: w * h * 4)
        let light = simd_normalize(SIMD3<Float>(0.3, 1, 0.5))
        for y in 0..<h {
            for x in 0..<w {
                let i = (y * w + x) * 4
                guard let hit = cast(pixelX: Float(x) + 0.5, y: Float(y) + 0.5, transform: transform) else {
                    (rgba[i], rgba[i + 1], rgba[i + 2]) = (40, 40, 48)
                    continue
                }
                let shade = 0.35 + 0.65 * max(0, simd_dot(hit.normal, light))
                let base: SIMD3<Float>
                if hit.onBox {
                    base = [240, 140, 40]
                } else {
                    let checker = (Int(floor(hit.point.x / 0.02)) + Int(floor(hit.point.z / 0.02))) & 1 == 0
                    base = checker ? [200, 200, 200] : [150, 150, 150]
                }
                let c = simd_clamp(base * shade, SIMD3(repeating: 0), SIMD3(repeating: 255))
                (rgba[i], rgba[i + 1], rgba[i + 2]) = (UInt8(c.x), UInt8(c.y), UInt8(c.z))
            }
        }
        return FrameImage(width: w, height: h, rgba: rgba)
    }
}
