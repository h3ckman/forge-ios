// SPDX-License-Identifier: MPL-2.0
import Foundation
import simd
import Testing
@testable import CaptureKit

@Suite("Camera Control's click")
@MainActor
struct CameraClickTests {
    /// The fake with depth stands in for ARKit (Part on a LiDAR phone).
    func depthCamera() -> LiveCamera {
        LiveCamera(engine: FakeCameraEngine(source: SyntheticFrames.orbit(count: 2, withImages: false), framesPerSecond: 0))
    }

    /// Without depth the fake stands in for AVFoundation (Scan's photos, phones without LiDAR).
    func photoCamera() -> LiveCamera {
        let lit = SyntheticFrames.frame(at: 0, withImage: false)
        let frame = CameraFrame(timestamp: 0, imageSize: lit.imageSize, intrinsics: lit.intrinsics,
                                cameraTransform: lit.cameraTransform)
        return LiveCamera(engine: FakeCameraEngine(source: [frame], framesPerSecond: 0))
    }

    @Test func theFakesStandForBothEngines() {
        #expect(depthCamera().engine == .arKit)
        #expect(photoCamera().engine == .avFoundation)
    }

    @Test func aClickTakesThePhotoWhenItComesBackUp() async {
        let camera = photoCamera()
        await camera.start()
        #expect(camera.clickAction(for: .began, isMeasuring: false, isCovered: false) == .ignore)
        #expect(camera.clickAction(for: .ended, isMeasuring: false, isCovered: false) == .takePhoto)
        #expect(camera.clickAction(for: .cancelled, isMeasuring: false, isCovered: false) == .ignore)
    }

    @Test func whileMeasuringAClickAddsAPoint() async throws {
        let camera = depthCamera()
        await camera.start()
        #expect(camera.clickAction(for: .ended, isMeasuring: true, isCovered: false, arKit: .delivered) == .addPoint)
        // The point it adds is the one the on-screen + adds: the middle of the view, from depth.
        let engine = try #require(camera.currentEngine as? FakeCameraEngine)
        let size = engine.viewSize ?? .init(width: 512, height: 384)
        #expect(camera.depthPoint(at: CGPoint(x: size.width / 2, y: size.height / 2)) != nil)
    }

    @Test func withoutDepthMeasuringFallsBackToThePhoto() async {
        let camera = photoCamera()
        await camera.start()
        #expect(camera.clickAction(for: .ended, isMeasuring: true, isCovered: false) == .takePhoto)
    }

    @Test func nothingHappensWhenTheCameraIsntLiveOrIsCovered() async {
        let camera = photoCamera()
        #expect(camera.clickAction(for: .ended, isMeasuring: false, isCovered: false) == .ignore)
        await camera.start()
        #expect(camera.clickAction(for: .ended, isMeasuring: false, isCovered: true) == .ignore)
        camera.stop()
        #expect(camera.clickAction(for: .ended, isMeasuring: false, isCovered: false) == .ignore)
    }

    @Test(arguments: [CaptureEventDelivery.delivered, .untested])
    func underARKitThePageListensUnlessD3SaysNo(_ delivery: CaptureEventDelivery) async {
        let camera = depthCamera()
        await camera.start()
        #expect(camera.listensForClicks(arKit: delivery))
        #expect(camera.clickAction(for: .ended, isMeasuring: false, isCovered: false, arKit: delivery) == .takePhoto)
    }

    @Test func whenD3SaysNoPartFallsBackToTheOnScreenShutter() async {
        let camera = depthCamera()
        await camera.start()
        #expect(!camera.listensForClicks(arKit: .notDelivered))
        #expect(camera.clickAction(for: .ended, isMeasuring: false, isCovered: false, arKit: .notDelivered) == .ignore)
        #expect(camera.clickAction(for: .ended, isMeasuring: true, isCovered: false, arKit: .notDelivered) == .ignore)
        // AVFoundation is unaffected: Scan's click still takes the photo.
        let photos = photoCamera()
        await photos.start()
        #expect(photos.clickAction(for: .ended, isMeasuring: false, isCovered: false, arKit: .notDelivered) == .takePhoto)
    }

    @Test func enginesThatNeverDeliver() {
        #expect(!CameraClick.listens(on: .objectCapture))
        #expect(!CameraClick.listens(on: .none))
        #expect(CameraClick.listens(on: .avFoundation, arKit: .notDelivered))
    }
}
