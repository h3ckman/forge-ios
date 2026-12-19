// SPDX-License-Identifier: AGPL-3.0-only
#if DEBUG
import CaptureKit
import ForgeUI
import ProjectFormat
import SwiftUI

// The camera cover (C2) at each layout class, on its side, full screen, measuring, with the
// panel, at an accessibility size, and with a played camera (SWIFTUI-3). The live camera, LiDAR
// and Object Capture are the device pass's: here the kit's placeholder or `FakeCameraEngine`.

private struct CameraCoverPreview: View {
    var goal: CaptureGoal = .part
    var layout: WorkspaceLayout = .compact
    var camera: LiveCamera?
    var showsPanel: Bool?
    var fullScreen = false
    var measuring = false
    var photoControls: PhotoControls?
    var focusMark: FocusMark?

    var body: some View {
        let flow = CreateFlow(session: .sample())
        flow.session.goal = goal
        return CameraScreenView(session: flow.session, camera: camera, drawsCamera: camera != nil, showsPanel: showsPanel,
                                fullScreen: fullScreen, measuring: measuring, photoControls: photoControls, focusMark: focusMark)
            .environment(flow)
            .environment(ProjectsStore.shared)
            .environment(AppRouter.shared)
            .environment(\.workspaceLayout, layout)
    }
}

#Preview("Camera · Part") { CameraCoverPreview() }

#Preview("Camera · Scan, lenses and Macro") {
    CameraCoverPreview(goal: .scan, photoControls: PhotoControls(lenses: PhotoLensHardware.proWithLiDAR.lenses, isMacroActive: true),
                  focusMark: FocusMark(point: CGPoint(x: 200, y: 380), locked: true))
}

#Preview("Camera · measuring") { CameraCoverPreview(measuring: true) }

#Preview("Camera · full screen") { CameraCoverPreview(fullScreen: true) }

#Preview("Camera · panel") { CameraCoverPreview(showsPanel: true) }

#Preview("Camera · played camera") { CameraCoverPreview(camera: LiveCamera(engine: FakeCameraEngine())) }

#Preview("Camera · on its side", traits: .landscapeLeft) { CameraCoverPreview(goal: .scan) }

#Preview("Camera · iPad", traits: .fixedLayout(width: 1180, height: 820)) {
    CameraCoverPreview(layout: .expanded).environment(\.horizontalSizeClass, .regular)
}

#Preview("Camera · AX5") { CameraCoverPreview().dynamicTypeSize(.accessibility5) }

#Preview("Camera · no camera") { CameraUnavailableView(reason: .noCamera) }

#Preview("Camera · access off") { CameraUnavailableView(reason: .denied) }
#endif
