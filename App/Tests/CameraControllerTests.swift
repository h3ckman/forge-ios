// SPDX-License-Identifier: AGPL-3.0-only
import CaptureKit
import Foundation
import ProjectFormat
import Testing
@testable import Forge

/// The camera cover's controller on played cameras: the goal moves the camera, Measure starts
/// and ends measuring (or asks for a size without depth), and anything over the camera stops
/// Camera Control's click from reaching it.
@Suite("Camera: the cover's controller") @MainActor
struct CameraControllerTests {
    /// Stands in for ARKit: frames with depth (Part on a LiDAR phone).
    static func depthCamera() -> LiveCamera {
        LiveCamera(engine: FakeCameraEngine(source: SyntheticFrames.orbit(count: 2, withImages: false), framesPerSecond: 0))
    }

    /// Stands in for AVFoundation: frames without depth (Scan, or a phone without LiDAR).
    static func photoCamera() -> LiveCamera {
        let lit = SyntheticFrames.frame(at: 0, withImage: false)
        let frame = CameraFrame(timestamp: 0, imageSize: lit.imageSize, intrinsics: lit.intrinsics, cameraTransform: lit.cameraTransform)
        return LiveCamera(engine: FakeCameraEngine(source: [frame], framesPerSecond: 0))
    }

    @Test("The goal picks the engine: Part takes ARKit where there's LiDAR, Scan AVFoundation")
    func goalPicksTheEngine() {
        let lidar = CameraHardware(hasBackCamera: true, hasLiDAR: true)
        #expect(CameraEngineKind.for(goal: CameraGoal(CaptureGoal.part), hardware: lidar) == .arKit)
        #expect(CameraEngineKind.for(goal: CameraGoal(CaptureGoal.scan), hardware: lidar) == .avFoundation)
        #expect(CameraEngineKind.for(goal: CameraGoal(CaptureGoal.part), hardware: CameraHardware(hasBackCamera: true, hasLiDAR: false)) == .avFoundation)
    }

    @Test("Switching goal moves the camera to it and ends measuring")
    func goalSwitchMovesTheCamera() async {
        let camera = Self.depthCamera()
        let controller = CameraController(session: CaptureSession(), camera: camera)
        await controller.start()
        controller.toggleMeasuring()
        #expect(controller.isMeasuring)
        controller.session.goal = .scan
        controller.goalChanged()
        await camera.settle()
        try? await Task.sleep(for: .milliseconds(50))
        #expect(camera.goal == .scan)
        #expect(!controller.isMeasuring)
        #expect(controller.focusMark == nil)
    }

    @Test("Measure starts and ends measuring with depth")
    func measuringToggles() async {
        let controller = CameraController(session: CaptureSession(), camera: Self.depthCamera())
        await controller.start()
        #expect(controller.isLive)
        controller.measuringToggle = true
        #expect(controller.isMeasuring)
        #expect(controller.coaching.hint == .measuring(.firstPoint))
        controller.measuringToggle = false
        #expect(!controller.isMeasuring)
        #expect(controller.entry == nil)
    }

    @Test("Without depth, Measure opens Enter a Size and says why")
    func measuringWithoutDepth() async {
        let controller = CameraController(session: CaptureSession(), camera: Self.photoCamera())
        await controller.start()
        controller.toggleMeasuring()
        #expect(!controller.isMeasuring)
        #expect(controller.entry == .typed(nil, noLiDAR: true))
    }

    @Test("Anything over the camera stops the click", arguments: CoveringState.allCases)
    func coveredBlocksClicks(_ state: CoveringState) async {
        let camera = Self.photoCamera()
        let controller = CameraController(session: CaptureSession(), camera: camera)
        await controller.start()
        #expect(!controller.isCovered(byAlert: false))
        #expect(camera.clickAction(for: .ended, isMeasuring: false, isCovered: controller.isCovered(byAlert: false)) == .takePhoto)
        state.apply(to: controller)
        let covered = controller.isCovered(byAlert: state == .alert)
        #expect(covered)
        #expect(camera.clickAction(for: .ended, isMeasuring: false, isCovered: covered) == .ignore)
    }

    @Test("The panel is a column on regular widths and a sheet on compact ones, never both")
    func panelPresentations() {
        let controller = CameraController(session: CaptureSession())
        controller.layoutChanged(.expanded, compactWidth: false)
        #expect(controller.panelColumn)
        #expect(!controller.panelSheet)
        controller.layoutChanged(.compact, compactWidth: true)
        #expect(!controller.panelColumn && !controller.panelSheet, "A narrow window doesn't open it by itself")
        controller.setPanel(true)
        #expect(!controller.panelColumn)
        #expect(controller.panelSheet)
        controller.panelSheet = false
        #expect(!controller.panelSheet)
        controller.layoutChanged(.expanded, compactWidth: false)
        #expect(!controller.panelColumn, "The person closed it: the layout doesn't reopen it")
        controller.enterFullScreen()
        controller.setPanel(true)
        #expect(!controller.panelColumn && !controller.panelSheet, "Full screen hides the panel")
    }

    @Test("A fresh draft resets the camera's count and ends measuring")
    func freshDraft() async {
        let controller = CameraController(session: CaptureSession(), camera: Self.depthCamera())
        await controller.start()
        controller.toggleMeasuring()
        controller.session = CaptureSession()
        #expect(!controller.isMeasuring)
        #expect(controller.camera?.conditions.photoCount == 0)
    }

    @Test("The Action button's route opens Create on its camera")
    func cameraRoute() throws {
        let router = AppRouter()
        #expect(router.open(try #require(URL(string: "forge://create/camera"))))
        #expect(router.tab == .create)
        #expect(router.createCamera == .part)
        #expect(!router.open(try #require(URL(string: "forge://create/elsewhere"))))
    }

    enum CoveringState: CaseIterable {
        case entry, guideMe, panelSheet, describing, scanCover, photoPicker, error, alert

        @MainActor func apply(to controller: CameraController) {
            switch self {
            case .entry: controller.entry = .typed(nil)
            case .guideMe: controller.showsGuideMe = true
            case .panelSheet:
                controller.layoutChanged(.compact, compactWidth: true)
                controller.setPanel(true)
            case .describing: controller.describing = true
            case .scanCover: controller.isUnderScanCover = true
            case .photoPicker: controller.showsPhotoPicker = true
            case .error: controller.problem = SaveProblem(message: "Something")
            case .alert: break
            }
        }
    }
}
