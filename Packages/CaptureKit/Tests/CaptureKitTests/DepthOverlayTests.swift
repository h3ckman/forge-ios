// SPDX-License-Identifier: MPL-2.0
import Foundation
import simd
import Testing
@testable import CaptureKit

/// The depth mesh's looks (docs/plans/create-camera.md, E1), the frame-rate gate and the
/// upright photo rule (E8).
@Suite("Depth overlay") struct DepthOverlayTests {
    /// A 1 m square of floor (y = 0) as a grid of `n` × `n` quads, faces up.
    static func floor(n: Int, size: Float = 1, at center: SIMD3<Float> = .zero) -> ([SIMD3<Float>], [SIMD3<UInt32>]) {
        var vertices: [SIMD3<Float>] = []
        for j in 0...n {
            for i in 0...n {
                vertices.append(center + [(Float(i) / Float(n) - 0.5) * size, 0, (Float(j) / Float(n) - 0.5) * size])
            }
        }
        var faces: [SIMD3<UInt32>] = []
        let row = UInt32(n + 1)
        for j in 0..<UInt32(n) {
            for i in 0..<UInt32(n) {
                let a = j * row + i, b = a + 1, c = a + row, d = c + 1
                faces.append([a, c, b])  // counterclockwise from above: normal +Y
                faces.append([b, c, d])
            }
        }
        return (vertices, faces)
    }

    @Test func eachEdgeOnceFromAbove() {
        let (v, f) = Self.floor(n: 1)
        let lines = DepthOverlayLines.build(vertices: v, faces: f, eye: [0, 0.5, 0], object: nil)
        #expect(lines.edgeCount == 5)  // four sides and the diagonal
        #expect(lines.dots.isEmpty)
    }

    @Test func theFarSideDoesntShowThrough() {
        let (v, f) = Self.floor(n: 2)
        let lines = DepthOverlayLines.build(vertices: v, faces: f, eye: [0, -0.5, 0], object: nil)
        #expect(lines.edgeCount == 0)
    }

    @Test func fadesWithDistance() {
        let style = DepthOverlayStyle.standard
        #expect(style.opacity(atDistance: 0.3) > style.opacity(atDistance: 1))
        #expect(style.opacity(atDistance: 1) > style.opacity(atDistance: 2))
        #expect(style.opacity(atDistance: 3) == 0)

        // A long strip of floor running away from the camera fills the bands nearest first.
        let (v, f) = Self.floor(n: 30, size: 6)
        let lines = DepthOverlayLines.build(vertices: v, faces: f, eye: [0, 0.3, 0], object: nil)
        #expect(lines.bands.count == 3)
        #expect(lines.bands.allSatisfy { !$0.isEmpty })
        // Nothing past the last band: the 6 m square's corners are beyond 2.5 m.
        for band in lines.bands {
            for i in stride(from: 0, to: band.count, by: 2) {
                let middle = (v[Int(band[i])] + v[Int(band[i + 1])]) / 2
                #expect(simd_distance(middle, [0, 0.3, 0]) <= 2.5)
            }
        }
    }

    @Test func dotsOnTheObjectInFocus() {
        let (v, f) = Self.floor(n: 10, size: 0.5)
        let object = ObjectBox(base: [0, -0.01, 0], size: [0.1, 0.05, 0.1], yaw: 0)
        let lines = DepthOverlayLines.build(vertices: v, faces: f, eye: [0, 0.5, 0.2], object: object)
        #expect(!lines.dots.isEmpty)
        #expect(lines.dots.allSatisfy { object.contains($0, margin: DepthOverlayStyle.standard.objectMargin) })
        // No edge touches a dotted vertex.
        let dotted = Set(v.indices.filter { object.contains(v[$0], margin: DepthOverlayStyle.standard.objectMargin) }.map(UInt32.init))
        #expect(lines.bands.joined().allSatisfy { !dotted.contains($0) })
    }

    /// Device check D2 reads this budget on an A17 Pro; on the Mac the build of a room-sized
    /// piece of mesh must at least stay well inside a frame.
    @Test func aBigMeshBuildsQuickly() {
        let (v, f) = Self.floor(n: 100, size: 3)  // 10k vertices, 20k faces
        let start = Date()
        let lines = DepthOverlayLines.build(vertices: v, faces: f, eye: [0, 1, 0], object: nil)
        let seconds = Date().timeIntervalSince(start)
        #expect(lines.edgeCount > 10_000)
        #expect(seconds < 0.5, "took \(seconds) s")
    }

    // MARK: Frame rate

    @Test func lowOnlyBelowTheFloorAndBackOnlyWellAboveIt() {
        var gate = FrameRateGate()
        var t: TimeInterval = 0
        for _ in 0..<90 { t += 1.0 / 60; gate.add(frameAt: t) }
        #expect(!gate.isLow)
        #expect(abs((gate.framesPerSecond ?? 0) - 60) < 2)
        for _ in 0..<40 { t += 1.0 / 20; gate.add(frameAt: t) }
        #expect(gate.isLow)
        // 35 fps is above the floor but not past recovery: still low.
        for _ in 0..<70 { t += 1.0 / 35; gate.add(frameAt: t) }
        #expect(gate.isLow)
        for _ in 0..<120 { t += 1.0 / 60; gate.add(frameAt: t) }
        #expect(!gate.isLow)
    }

    @Test func notLowBeforeAFullSecond() {
        var gate = FrameRateGate()
        gate.add(frameAt: 0)
        gate.add(frameAt: 0.2)
        #expect(!gate.isLow && gate.framesPerSecond == nil)
    }

    @Test func budget() {
        var budget = OverlayBudget(samples: 4)
        for ms in [2.0, 3, 3, 4] { budget.add(ms / 1000) }
        #expect(!budget.isOver)
        #expect(abs(budget.worst - 0.004) < 1e-9)
        for _ in 0..<4 { budget.add(0.006) }
        #expect(budget.isOver)
    }

    // MARK: Upright photos

    @Test func photoOrientationFromTheViewRotation() {
        #expect(CameraRotation.exifOrientation(forViewRotationAngle: 0) == .up)
        #expect(CameraRotation.exifOrientation(forViewRotationAngle: 90) == .right)  // portrait
        #expect(CameraRotation.exifOrientation(forViewRotationAngle: 180) == .down)
        #expect(CameraRotation.exifOrientation(forViewRotationAngle: 270) == .left)
        #expect(CameraRotation.exifOrientation(forViewRotationAngle: 359) == .up)
        #expect(CameraRotation.exifOrientation(forViewRotationAngle: 100) == .right)
        #expect(CameraRotation.exifOrientation(forViewRotationAngle: .nan) == nil)
    }
}
