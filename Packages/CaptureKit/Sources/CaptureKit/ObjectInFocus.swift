// SPDX-License-Identifier: MPL-2.0
import Foundation
import Observation
import simd

/// Follows the object in focus from frame to frame (docs/plans/create-camera.md, E2): the
/// engine hands it frames with their subject masks a few times a second and the latest
/// camera pose every frame; the camera page draws what it holds. A tap on another object
/// moves the focus there. Sizes are smoothed so the size line doesn't flicker.
@MainActor @Observable
public final class ObjectInFocusTracker {
    /// The object now, or `nil` when none is in view.
    public private(set) var object: ObjectInFocus?
    /// Where the camera is now, for drawing; updated every frame.
    public var projection: CameraProjection?
    /// When off, nothing is found or drawn (measuring, or another goal).
    public var isEnabled = true {
        didSet { if !isEnabled { object = nil } }
    }

    /// The world point the focus follows: the object's middle, or where the person tapped.
    @ObservationIgnored public private(set) var focusPoint: SIMD3<Float>?
    /// Frames without the object before it's let go.
    @ObservationIgnored private var misses = 0
    @ObservationIgnored private var last: (frame: CameraFrame, mask: SubjectMask)?
    /// The points of the object's last few frames, each frame's on its own.
    @ObservationIgnored private var pool: [[SIMD3<Float>]] = []

    /// How much of each new size goes into the one shown.
    nonisolated public static let smoothing: Float = 0.4
    /// Frames in a row without the object before the box goes.
    nonisolated public static let missesBeforeLosing = 3
    /// About five times a second (Vision's subject mask costs tens of milliseconds).
    nonisolated public static let interval: TimeInterval = 0.2
    /// Frames whose points are pooled: about a second and a half, so a slow move round the
    /// object fills in its far sides, and a moved object soon lets go of where it was.
    nonisolated public static let pooledFrames = 8
    /// Pooled points are thinned to one per cube this size (meters).
    nonisolated public static let poolSpacing: Float = 0.002

    public init() {}

    /// Finds the object in `frame` now, on the main actor (frames from code; tests, previews).
    public func update(frame: CameraFrame, mask: SubjectMask) {
        guard isEnabled else { return }
        last = (frame, mask)
        apply(ObjectInFocus.locate(in: frame, mask: mask, focus: focusPoint))
        projection = projection ?? CameraProjection(frame: frame)
    }

    /// Takes what was found off the main actor (`ObjectInFocus.locate` with `focusPoint`).
    public func apply(_ found: ObjectInFocus?) {
        guard isEnabled else { return }
        guard let found else {
            misses += 1
            if misses >= Self.missesBeforeLosing { object = nil }
            return
        }
        misses = 0
        if let object, simd_distance(object.box.center, found.box.center) < 0.03 {
            pool.append(found.points)
            if pool.count > Self.pooledFrames { pool.removeFirst() }
            let pooled = found.refitted(to: Self.thin(pool.joined(), spacing: Self.poolSpacing))
            self.object = Self.blend(object, pooled)
        } else {
            // Another object, or this one moved: start again from this frame.
            pool = [found.points]
            object = found
        }
        focusPoint = object?.box.center
    }

    /// Moves the focus to the object at `world` (a point the person tapped), at once when the
    /// last frame shows one there.
    public func focus(on world: SIMD3<Float>) {
        focusPoint = world
        object = nil
        pool = []
        misses = 0
        if let last { apply(ObjectInFocus.locate(in: last.frame, mask: last.mask, focus: world)) }
    }

    public func clear() {
        object = nil
        focusPoint = nil
        last = nil
        pool = []
        misses = 0
    }

    /// One point per cube of `spacing` meters.
    static func thin(_ points: some Sequence<SIMD3<Float>>, spacing: Float) -> [SIMD3<Float>] {
        var seen = Set<SIMD3<Int32>>()
        var kept: [SIMD3<Float>] = []
        for p in points {
            let cell = SIMD3<Int32>((p / spacing).rounded(.down))
            if seen.insert(cell).inserted { kept.append(p) }
        }
        return kept
    }

    static func blend(_ old: ObjectInFocus, _ new: ObjectInFocus) -> ObjectInFocus {
        let k = smoothing
        var result = new
        result.box.size = old.box.size * (1 - k) + new.box.size * k
        result.box.base = old.box.base * (1 - k) + new.box.base * k
        result.cameraDistance = old.cameraDistance * (1 - k) + new.cameraDistance * k
        // Values are smoothed; the tolerance follows the new frame's confidence.
        result.size = ObjectSize(box: result.box, cameraDistance: result.cameraDistance, confidence: new.size.confidence)
        return result
    }
}

extension SyntheticFrames {
    /// A frame from `angle` as a phone held upright takes it: the camera rolled a quarter turn,
    /// so the sensor's landscape image, turned upright as the preview shows it, has the
    /// world's up at the top. `frame(at:)` is a phone held on its side.
    public static func portraitFrame(at angle: Float, timestamp: TimeInterval = 0, withImage: Bool = true) -> CameraFrame {
        let eye = SIMD3<Float>(orbitRadius * sin(angle), orbitHeight, orbitRadius * cos(angle))
        let level = lookAt(eye: eye, target: [0, boxSize.y / 2, 0])
        // The sensor's x runs down the world, its y along the old right.
        let transform = simd_float4x4(columns: (-level.columns.1, level.columns.0, level.columns.2, level.columns.3))
        return CameraFrame(timestamp: timestamp, imageSize: imageSize, intrinsics: intrinsics, cameraTransform: transform,
                           depth: renderDepth(transform: transform), image: withImage ? renderImage(transform: transform) : nil)
    }

    /// The subject mask Vision would give for a synthetic frame: the box is object 1, at
    /// half the image's resolution.
    public static func subjectMask(for frame: CameraFrame) -> SubjectMask {
        let w = frame.imageSize.x / 2, h = frame.imageSize.y / 2
        var labels = [UInt8](repeating: 0, count: w * h)
        for y in 0..<h {
            for x in 0..<w {
                if let hit = cast(pixelX: (Float(x) + 0.5) * 2, y: (Float(y) + 0.5) * 2, transform: frame.cameraTransform), hit.onBox {
                    labels[y * w + x] = 1
                }
            }
        }
        return SubjectMask(width: w, height: h, labels: labels)
    }
}

#if canImport(ImageIO)
import CoreGraphics

extension FrameImage {
    /// The image for drawing, in the sensor's orientation (show it turned a quarter clockwise).
    public var cgImage: CGImage? { FrameImageCoding.cgImage(self) }
}
#endif
