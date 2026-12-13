// SPDX-License-Identifier: MPL-2.0
import CoreGraphics
import Foundation
import simd
import Testing
@testable import CaptureKit

/// The object in focus (docs/plans/create-camera.md, E2) on synthetic frames: a box of known
/// size (84 × 78 × 45 mm, x × y × z) on a table, so every size has a right answer.
@Suite("Object in focus") struct ObjectInFocusTests {
    static let expected = (width: 84.0, depth: 45.0, height: 78.0)

    @Test("The box and its size from a frame, all the way round", arguments: [0, 1, 2, 3, 5, 7, 9, 11])
    func boxFromSyntheticFrame(step: Int) throws {
        let frame = SyntheticFrames.frame(at: Float(step) / 12 * 2 * .pi, withImage: false)
        let found = try #require(ObjectInFocus.locate(in: frame, mask: SyntheticFrames.subjectMask(for: frame)))
        // A depth pixel covers about 1.7 mm at this distance; the box should be within a few.
        #expect(abs(found.size.widthMM - Self.expected.width) <= 4, "width \(found.size.widthMM)")
        #expect(abs(found.size.depthMM - Self.expected.depth) <= 4, "depth \(found.size.depthMM)")
        #expect(abs(found.size.heightMM - Self.expected.height) <= 4, "height \(found.size.heightMM)")
        // Upright on the table, centered on the origin.
        #expect(abs(found.box.base.y) < 0.003)
        #expect(simd_length(SIMD2(found.box.base.x, found.box.base.z)) < 0.004)
        // The box's width runs along the world's x (yaw 0 or a half turn).
        #expect(abs(sin(found.box.yaw)) < 0.06, "yaw \(found.box.yaw)")
    }

    @Test func toleranceFollowsTheLiDARRule() throws {
        let frame = SyntheticFrames.frame(at: 0.4, withImage: false)
        let found = try #require(ObjectInFocus.locate(in: frame, mask: SyntheticFrames.subjectMask(for: frame)))
        #expect(found.size.confidence == .high)
        #expect(found.size.toleranceMM == Measuring.lidarToleranceMM(cameraDistance: found.cameraDistance, confidence: .high))
        #expect(found.cameraDistance > 0.25 && found.cameraDistance < 0.4)
    }

    @Test func lowConfidenceDoublesTheTolerance() throws {
        var frame = SyntheticFrames.frame(at: 0.4, withImage: false)
        let depth = try #require(frame.depth)
        frame.depth = DepthMap(width: depth.width, height: depth.height, meters: depth.meters,
                               confidence: [UInt8](repeating: UInt8(DepthConfidence.medium.rawValue), count: depth.meters.count))
        let found = try #require(ObjectInFocus.locate(in: frame, mask: SyntheticFrames.subjectMask(for: frame)))
        #expect(found.size.confidence == .medium)
        #expect(found.size.toleranceMM == Measuring.lidarToleranceMM(cameraDistance: found.cameraDistance, confidence: .medium))
        #expect(found.size.toleranceMM >= 2 * Measuring.lidarToleranceMM(cameraDistance: found.cameraDistance, confidence: .high) - 1)
    }

    @Test func nothingWithoutAnObjectOrDepth() {
        var frame = SyntheticFrames.frame(at: 0, withImage: false)
        let empty = SubjectMask(width: 4, height: 3, labels: Array(repeating: 0, count: 12))
        #expect(ObjectInFocus.locate(in: frame, mask: empty) == nil)
        let mask = SyntheticFrames.subjectMask(for: frame)
        frame.depth = nil
        #expect(ObjectInFocus.locate(in: frame, mask: mask) == nil)
    }

    // MARK: Fitting points

    /// Points on the visible faces of a box turned 30°, as a camera would see them.
    static func boxSurface(size: SIMD3<Float>, yaw: Float, base: SIMD3<Float>) -> [SIMD3<Float>] {
        let box = ObjectBox(base: base, size: size, yaw: yaw)
        let (u, v) = box.axes
        var points: [SIMD3<Float>] = []
        let n = 24
        for i in 0...n {
            for j in 0...n {
                let a = Float(i) / Float(n) - 0.5, b = Float(j) / Float(n)
                let c = Float(j) / Float(n) - 0.5
                points.append(base + u * a * size.x + v * size.z / 2 + [0, b * size.y, 0])  // front
                points.append(base + v * (Float(i) / Float(n) - 0.5) * size.z + u * size.x / 2 + [0, b * size.y, 0])  // side
                points.append(base + u * a * size.x + v * c * size.z + [0, size.y, 0])  // top
            }
        }
        return points
    }

    @Test func fitsATurnedBox() throws {
        let size = SIMD3<Float>(0.12, 0.05, 0.07)
        let points = Self.boxSurface(size: size, yaw: .pi / 6, base: [0.1, 0.02, -0.3])
        let box = try #require(ObjectBox.fit(points: points, supportY: 0.02))
        #expect(simd_length(box.size - size) < 0.002, "size \(box.size)")
        // A rectangle's turn repeats every half turn.
        let turn = (box.yaw - .pi / 6).truncatingRemainder(dividingBy: .pi)
        #expect(abs(sin(turn)) < 0.03, "yaw \(box.yaw)")
        #expect(simd_distance(box.base, [0.1, 0.02, -0.3]) < 0.002)
    }

    @Test func widthIsTheLongerSide() throws {
        let points = Self.boxSurface(size: [0.03, 0.02, 0.09], yaw: 0, base: .zero)
        let box = try #require(ObjectBox.fit(points: points, supportY: 0))
        #expect(box.size.x > box.size.z)
        #expect(abs(box.size.x - 0.09) < 0.002 && abs(box.size.z - 0.03) < 0.002)
    }

    @Test func strayPointsDontStretchTheBox() throws {
        var points = Self.boxSurface(size: [0.08, 0.04, 0.05], yaw: 0, base: .zero)
        points += [[0.4, 0.02, 0], [-0.3, 0.01, 0.2], [0, 0.3, 0]]
        let box = try #require(ObjectBox.fit(points: points, supportY: 0))
        #expect(box.size.x < 0.09 && box.size.y < 0.05)
    }

    @Test func tooFewPoints() {
        #expect(ObjectBox.fit(points: [[0, 0, 0], [0.1, 0.1, 0.1]]) == nil)
    }

    @Test func smallObjectsAreTooUncertain() {
        let size = ObjectSize(box: ObjectBox(base: .zero, size: [0.03, 0.02, 0.025], yaw: 0), cameraDistance: 0.3, confidence: .high)
        #expect(size.toleranceMM == 8)
        #expect(size.isTooUncertain(.width))  // 8 mm on 30 mm
        let big = ObjectSize(box: ObjectBox(base: .zero, size: [0.12, 0.06, 0.09], yaw: 0), cameraDistance: 0.3, confidence: .high)
        #expect(!big.isTooUncertain(.width) && !big.isTooUncertain(.height) && !big.isTooUncertain(.depth))
    }

    // MARK: Drawing

    @Test func projectionUndoesUnprojection() throws {
        let frame = SyntheticFrames.frame(at: 1.1, withImage: false)
        let projection = CameraProjection(frame: frame)
        for n in [SIMD2<Double>(0.5, 0.5), [0.2, 0.7], [0.9, 0.1]] {
            let point = try #require(frame.depthPoint(atNormalizedImage: n))
            let (back, depth) = try #require(projection.normalizedImagePoint(point.world))
            #expect(simd_distance(back, n) < 0.005)
            #expect(abs(depth - point.cameraDistance) < 0.0001)
        }
        // Behind the camera.
        let behind = frame.cameraPosition + (frame.cameraPosition - SIMD3(0, 0.04, 0))
        #expect(projection.normalizedImagePoint(behind) == nil)
    }

    @Test func viewPointUndoesFrameDisplay() throws {
        let image = SyntheticFrames.imageSize
        for size in [CGSize(width: 393, height: 852), CGSize(width: 1024, height: 1366), CGSize(width: 852, height: 393)] {
            for view in [CGPoint(x: size.width / 2, y: size.height / 2), CGPoint(x: size.width * 0.3, y: size.height * 0.6)] {
                guard let n = FrameDisplay.normalizedImagePoint(forView: view, viewSize: size, imageSize: image) else { continue }
                let back = FrameDisplay.viewPoint(forNormalizedImage: n, viewSize: size, imageSize: image)
                #expect(abs(back.x - view.x) < 0.5 && abs(back.y - view.y) < 0.5)
            }
        }
    }

    @Test func threeEdgesHideBehindABoxSeenFromAboveAtAnAngle() {
        let box = ObjectBox(base: .zero, size: [0.084, 0.078, 0.045], yaw: 0)
        let hidden = box.hiddenEdges(seenFrom: [0.2, 0.2, 0.3])
        #expect(hidden.filter { $0 }.count == 3)
        // The corner they meet at is the one at the back, bottom, away from the eye: corner 0.
        for (i, e) in ObjectBox.edges.enumerated() where hidden[i] {
            #expect(e.0 == 0 || e.1 == 0)
        }
        // Straight from the front, at mid height: only the front face shows.
        #expect(box.hiddenEdges(seenFrom: [0, 0.039, 1]).filter { !$0 }.count == 4)
    }

    @Test func drawingLaysTheBoxOutInTheView() throws {
        let frame = SyntheticFrames.frame(at: 0.5, withImage: false)
        let found = try #require(ObjectInFocus.locate(in: frame, mask: SyntheticFrames.subjectMask(for: frame)))
        let size = CGSize(width: 393, height: 852)
        let drawing = try #require(found.drawing(with: CameraProjection(frame: frame), viewSize: size))
        #expect(drawing.corners.count == 8 && drawing.edges.count == 12)
        #expect(drawing.edges.filter(\.hidden).count == 3)
        #expect(drawing.outline.count >= 4)
        // The box is in the middle of the view, the size line below its lowest corner.
        #expect(drawing.corners.allSatisfy { (0...size.width).contains($0.x) && (0...size.height).contains($0.y) })
        #expect(drawing.labelAnchor.y == drawing.corners.map(\.y).max())
        #expect(abs(drawing.labelAnchor.x - size.width / 2) < 40)
    }

    // MARK: Following it

    /// The synthetic frame's mask with a second object: a patch of table to the box's left.
    static func twoObjects(_ frame: CameraFrame) -> SubjectMask {
        var mask = SyntheticFrames.subjectMask(for: frame)
        for y in mask.height * 2 / 3..<mask.height {
            for x in 0..<mask.width / 5 where mask.labels[y * mask.width + x] == 0 {
                mask.labels[y * mask.width + x] = 2
            }
        }
        return mask
    }

    @MainActor @Test func aTapMovesTheFocusToAnotherObject() throws {
        let frame = SyntheticFrames.frame(at: 0, withImage: false)
        let mask = Self.twoObjects(frame)
        let tracker = ObjectInFocusTracker()
        tracker.update(frame: frame, mask: mask)
        #expect(tracker.object?.instance == 1)  // the one in the middle

        let patch = try #require(frame.depthPoint(atNormalizedImage: [0.1, 0.9]))
        #expect(mask.label(atNormalized: [0.1, 0.9]) == 2)
        tracker.focus(on: patch.world)
        #expect(tracker.object?.instance == 2)
        // It stays on the new object on the next frame.
        tracker.update(frame: frame, mask: mask)
        #expect(tracker.object?.instance == 2)
    }

    @MainActor @Test func theBoxGoesAfterAFewFramesWithoutIt() {
        let frame = SyntheticFrames.frame(at: 0, withImage: false)
        let tracker = ObjectInFocusTracker()
        tracker.update(frame: frame, mask: SyntheticFrames.subjectMask(for: frame))
        #expect(tracker.object != nil)
        let empty = SubjectMask(width: 2, height: 2, labels: [0, 0, 0, 0])
        tracker.update(frame: frame, mask: empty)
        tracker.update(frame: frame, mask: empty)
        #expect(tracker.object != nil)  // a missed frame or two keeps it
        tracker.update(frame: frame, mask: empty)
        #expect(tracker.object == nil)
    }

    /// One view never sees the far side; frames from round the object fill it in.
    @MainActor @Test func framesFromAroundTightenTheBox() throws {
        let tracker = ObjectInFocusTracker()
        let frames = SyntheticFrames.orbit(count: 12, withImages: false)
        var sizes: [ObjectSize] = []
        for frame in frames.prefix(8) {
            tracker.update(frame: frame, mask: SyntheticFrames.subjectMask(for: frame))
            sizes.append(try #require(tracker.object?.size))
        }
        #expect(sizes.allSatisfy { abs($0.widthMM - Self.expected.width) <= 4 && abs($0.heightMM - Self.expected.height) <= 4 })
        let last = try #require(sizes.last)
        #expect(abs(last.widthMM - Self.expected.width) <= 2, "width \(last.widthMM)")
        #expect(abs(last.depthMM - Self.expected.depth) <= 2, "depth \(last.depthMM)")
        #expect(abs(last.heightMM - Self.expected.height) <= 2, "height \(last.heightMM)")
    }

    @MainActor @Test func pooledPointsAreThinned() {
        let points = (0..<1000).map { i in SIMD3<Float>(Float(i % 10) * 0.0001, 0, 0) }
        #expect(ObjectInFocusTracker.thin(points, spacing: 0.002).count == 1)
    }

    @MainActor @Test func offFindsNothing() {
        let frame = SyntheticFrames.frame(at: 0, withImage: false)
        let tracker = ObjectInFocusTracker()
        tracker.isEnabled = false
        tracker.update(frame: frame, mask: SyntheticFrames.subjectMask(for: frame))
        #expect(tracker.object == nil)
    }
}

@Suite("Synthetic frames held upright") struct PortraitFrameTests {
    /// Shown turned upright, the world's up is at the top of the view: the box's top is
    /// above its bottom on screen.
    @Test func upIsUpInAPortraitView() throws {
        let frame = SyntheticFrames.portraitFrame(at: 0.3, withImage: false)
        let projection = CameraProjection(frame: frame)
        let view = CGSize(width: 393, height: 852)
        let bottom = try #require(projection.viewPoint([0, 0, 0], viewSize: view))
        let top = try #require(projection.viewPoint([0, 0.078, 0], viewSize: view))
        #expect(top.y < bottom.y - 50 && abs(top.x - bottom.x) < 20)
        // The box is still found and sized the same.
        let found = try #require(ObjectInFocus.locate(in: frame, mask: SyntheticFrames.subjectMask(for: frame)))
        #expect(abs(found.size.heightMM - 78) <= 4)
    }

    @Test func aPhoneOnItsSideSeesUpAtTheTopUnturned() throws {
        let frame = SyntheticFrames.frame(at: 0.3, withImage: false)
        let projection = CameraProjection(frame: frame, display: .landscapeFill)
        let view = CGSize(width: 852, height: 393)
        let bottom = try #require(projection.viewPoint([0, 0, 0], viewSize: view))
        let top = try #require(projection.viewPoint([0, 0.078, 0], viewSize: view))
        #expect(top.y < bottom.y - 30 && abs(top.x - bottom.x) < 20)
    }
}
