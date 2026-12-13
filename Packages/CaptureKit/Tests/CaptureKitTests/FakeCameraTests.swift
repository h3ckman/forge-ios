// SPDX-License-Identifier: MPL-2.0
import Foundation
import simd
import Testing
@testable import CaptureKit

@Suite("Synthetic frames and the fake engine")
@MainActor
struct FakeCameraTests {
    static let front = SyntheticFrames.frame(at: 0, withImage: false)
    let box = SyntheticFrames.boxSize

    @Test func theFakeUnprojectsAsTheLiveCameraDoes() throws {
        let frame = Self.front
        for point in [SIMD2(0.5, 0.5), SIMD2(0.3, 0.7), SIMD2(0.9, 0.1)] {
            let p = try #require(frame.depthPoint(atNormalizedImage: point))
            let sample = try #require(frame.depth?.sample(atNormalized: point))
            let pixel = SIMD2<Float>(Float(point.x) * 512, Float(point.y) * 384)
            let expected = Measuring.unproject(pixel: pixel, depth: sample.meters, intrinsics: frame.intrinsics, cameraTransform: frame.cameraTransform)
            #expect(p.world == expected)
            #expect(p.cameraDistance == sample.meters)
        }
    }

    @Test func theMiddleOfTheFirstFrameIsOnTheBoxsFront() throws {
        let p = try #require(Self.front.depthPoint(atNormalizedImage: [0.5, 0.5]))
        #expect(abs(p.world.z - box.z / 2) < 0.001)
        #expect(abs(p.world.x) < 0.002)
        #expect((0...box.y).contains(p.world.y))
        #expect(p.confidence == .high)
    }

    @Test func depthAcrossTheFrontMeasuresTheBoxsWidth() throws {
        let frame = Self.front
        let depth = try #require(frame.depth)
        // Every depth pixel along the middle row that lands on the front face.
        let onFront = (0..<depth.width).compactMap { x -> SIMD3<Float>? in
            let point = SIMD2((Double(x) + 0.5) / Double(depth.width), 0.5)
            guard let p = frame.depthPoint(atNormalizedImage: point)?.world, abs(p.z - box.z / 2) < 0.0005 else { return nil }
            return p
        }
        let xs = onFront.map(\.x)
        let width = try #require(xs.max()) - xs.min()!
        // One depth pixel is under 2 mm at this distance.
        #expect(abs(width - box.x) < 0.004)
    }

    @Test func everyFrameSeesTheBoxFromItsOwnSide() throws {
        let frames = SyntheticFrames.orbit(count: 4, withImages: false)
        for frame in frames {
            let p = try #require(frame.depthPoint(atNormalizedImage: [0.5, 0.5])).world
            let half = box / 2
            let onFace = abs(abs(p.x) - half.x) < 0.001 || abs(abs(p.z) - half.z) < 0.001 || abs(p.y - box.y) < 0.001
            #expect(onFace)
            #expect(simd_distance(frame.cameraPosition, [0, SyntheticFrames.orbitHeight, 0]) - SyntheticFrames.orbitRadius < 1e-5)
        }
    }

    @Test func theTableIsAtZero() throws {
        // Low in the image, below the box: the table.
        let p = try #require(Self.front.depthPoint(atNormalizedImage: [0.5, 0.97])).world
        #expect(abs(p.y) < 0.001)
    }

    @Test func viewPointsMapOntoTheUprightImage() throws {
        let size = SyntheticFrames.imageSize  // 512 × 384, shown upright as 384 × 512
        let center = try #require(FrameDisplay.normalizedImagePoint(forView: CGPoint(x: 192, y: 256), viewSize: CGSize(width: 384, height: 512), imageSize: size))
        #expect(abs(center.x - 0.5) < 1e-9 && abs(center.y - 0.5) < 1e-9)
        // The upright view's top is the sensor image's left; its left is the sensor's bottom.
        let top = try #require(FrameDisplay.normalizedImagePoint(forView: CGPoint(x: 192, y: 0), viewSize: CGSize(width: 384, height: 512), imageSize: size))
        #expect(abs(top.x) < 1e-9 && abs(top.y - 0.5) < 1e-9)
        let left = try #require(FrameDisplay.normalizedImagePoint(forView: CGPoint(x: 0, y: 256), viewSize: CGSize(width: 384, height: 512), imageSize: size))
        #expect(abs(left.x - 0.5) < 1e-9 && abs(left.y - 1) < 1e-9)
        // A wider view crops the image's ends; its middle stays the image's middle.
        let wide = try #require(FrameDisplay.normalizedImagePoint(forView: CGPoint(x: 400, y: 300), viewSize: CGSize(width: 800, height: 600), imageSize: size))
        #expect(abs(wide.x - 0.5) < 1e-9 && abs(wide.y - 0.5) < 1e-9)
        #expect(FrameDisplay.normalizedImagePoint(forView: CGPoint(x: -1, y: 0), viewSize: CGSize(width: 384, height: 512), imageSize: size) == nil)
    }

    @Test func theFakeEngineMeasuresThroughLiveCamera() async throws {
        let engine = FakeCameraEngine(source: [Self.front], framesPerSecond: 0)
        let camera = LiveCamera(engine: engine)
        #expect(camera.backend == .lidar)
        #expect(camera.canMeasure)
        await camera.start()
        #expect(camera.isRunning)
        #expect(camera.access == .granted)
        #expect(camera.conditions.centerDistance == Self.front.centerDistance)
        // The middle of the upright view is the middle of the image.
        let shown = FrameDisplay.shownSize(imageSize: SyntheticFrames.imageSize)
        let p = try #require(camera.depthPoint(at: CGPoint(x: shown.width / 2, y: shown.height / 2)))
        #expect(p == Self.front.depthPoint(atNormalizedImage: [0.5, 0.5]))
        camera.addMarker(at: p)
        #expect(engine.markers == [p])
        camera.resetCapture()
        #expect(engine.markers.isEmpty)
    }

    @Test func fakePhotosRecordWhereTheyWereTakenFrom() async throws {
        let frames = SyntheticFrames.orbit(count: 4)
        let engine = FakeCameraEngine(source: frames, framesPerSecond: 0)
        let camera = LiveCamera(engine: engine)
        await camera.start()
        for _ in 0..<4 {
            let data = try await camera.takePhoto()
            #expect(!data.isEmpty)
            await engine.advance()
        }
        #expect(camera.conditions.photoCount == 4)
        let center = try #require(camera.conditions.coverage.center)
        #expect(abs(center.z - box.z / 2) < 0.001)  // the box's front, from the first photo's depth
        #expect(camera.conditions.coverage.sectors.count == 4)
        #expect(engine.index == 0)  // round again after the last
    }

    @Test func framesWithoutDepthActLikeTheCamera() async {
        var frame = Self.front
        frame.depth = nil
        let camera = LiveCamera(engine: FakeCameraEngine(source: [frame], framesPerSecond: 0))
        #expect(camera.backend == .camera)
        #expect(!camera.canMeasure)
        #expect(LiveCamera(engine: FakeCameraEngine(source: [CameraFrame]())).backend == .unavailable)
    }

    @Test func theFakePlaysByItself() async throws {
        final class Count { var readings = 0 }
        let count = Count()
        let engine = FakeCameraEngine(source: SyntheticFrames.orbit(count: 3, withImages: false), framesPerSecond: 100)
        engine.onReading = { _ in count.readings += 1 }
        await engine.start()
        for _ in 0..<100 where count.readings <= 2 { try await Task.sleep(for: .milliseconds(50)) }
        await engine.stop()
        #expect(count.readings > 2)
        let stopped = count.readings
        try await Task.sleep(for: .milliseconds(50))
        #expect(count.readings == stopped)
    }
}
