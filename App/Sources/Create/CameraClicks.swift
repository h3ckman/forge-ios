// SPDX-License-Identifier: AGPL-3.0-only
import AVKit
import CaptureKit
import os
import SwiftUI

extension View {
    /// Camera Control's click and the volume buttons on Create's camera page: the shutter, or a
    /// measuring point while measuring (docs/plans/create-camera.md, E5). Where the engine
    /// running never gets clicks (`CameraClick.delivery`) the page doesn't listen, so the
    /// volume buttons keep the volume and the on-screen shutter is the only one.
    func cameraClicks(_ camera: LiveCamera?, isMeasuring: Bool, isCovered: Bool,
                      perform: @escaping (CameraClickAction) -> Void) -> some View {
        modifier(CameraClicks(camera: camera, isMeasuring: isMeasuring, isCovered: isCovered, perform: perform))
    }
}

private struct CameraClicks: ViewModifier {
    let camera: LiveCamera?
    let isMeasuring: Bool
    let isCovered: Bool
    let perform: (CameraClickAction) -> Void

    static let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "forge", category: "camera")

    func body(content: Content) -> some View {
        content.onCameraCaptureEvent(isEnabled: camera?.listensForClicks() == true) { event in
            guard let camera else { return }
            let phase = CameraClickPhase(event.phase)
            let action = camera.clickAction(for: phase, isMeasuring: isMeasuring, isCovered: isCovered)
            // Device check D3 reads this: whether clicks arrive while ARKit holds the camera.
            Self.log.info("Camera click \(String(describing: phase), privacy: .public) with \(String(describing: camera.engine), privacy: .public): \(String(describing: action), privacy: .public)")
            if action != .ignore { perform(action) }
        }
    }
}

private extension CameraClickPhase {
    init(_ phase: AVCaptureEventPhase) {
        switch phase {
        case .began: self = .began
        case .ended: self = .ended
        default: self = .cancelled
        }
    }
}
