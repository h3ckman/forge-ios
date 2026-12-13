// SPDX-License-Identifier: MPL-2.0
import Foundation

/// What a hardware click does on Create's camera page: Camera Control's press or a volume
/// button, which the system delivers through the capture-event interaction
/// (`onCameraCaptureEvent`). Decided in docs/plans/create-camera.md, E5.
public enum CameraClickAction: Sendable, Equatable {
    /// The same as the on-screen shutter.
    case takePhoto
    /// While measuring: a point at the middle of the view, as the on-screen **+** places it.
    case addPoint
    /// Nothing: the press hasn't finished, the camera isn't live, or something covers it.
    case ignore
}

/// How far a click has got. The action happens when the button comes back up, as in the
/// Camera app, so a press that the system cancels does nothing.
public enum CameraClickPhase: Sendable, Equatable {
    case began, ended, cancelled
}

/// Whether the system delivers clicks while an engine holds the camera.
public enum CaptureEventDelivery: Sendable, Equatable {
    case delivered
    /// Clicks never reach the app: the page doesn't listen, so the volume buttons keep changing
    /// the volume, and the on-screen shutter is the only one.
    case notDelivered
    /// Not checked on a device yet: the page listens, and the on-screen shutter still works if
    /// nothing arrives.
    case untested
}

public enum CameraClick {
    /// Under ARKit: device check D3 (docs/plans/create-camera.md). The interaction is built for
    /// an `AVCaptureSession` the app runs; ARKit runs its own, so it may not deliver. Set this to
    /// what D3 shows; `.notDelivered` makes Part's on-screen shutter the only one.
    public static let arKitDelivery: CaptureEventDelivery = .untested

    /// Whether clicks reach the app while `engine` holds the camera.
    public static func delivery(for engine: CameraEngineKind,
                                arKit: CaptureEventDelivery = arKitDelivery) -> CaptureEventDelivery {
        switch engine {
        case .avFoundation: .delivered
        case .arKit: arKit
        // Object Capture's own view takes the clicks; with no camera there is nothing to take.
        case .objectCapture, .none: .notDelivered
        }
    }

    /// Whether the page listens for clicks at all while `engine` holds the camera.
    public static func listens(on engine: CameraEngineKind,
                               arKit: CaptureEventDelivery = arKitDelivery) -> Bool {
        delivery(for: engine, arKit: arKit) != .notDelivered
    }

    /// What a click does. Exactly what the on-screen shutter would do, which is disabled under
    /// the same conditions (`cameraIsLive`).
    /// - Parameters:
    ///   - isMeasuring: the shutter is **+** and adds a point.
    ///   - cameraIsLive: the engine is running.
    ///   - isCovered: a sheet, the keyboard or a cover is over the camera.
    public static func action(for phase: CameraClickPhase, isMeasuring: Bool,
                              cameraIsLive: Bool, isCovered: Bool) -> CameraClickAction {
        guard phase == .ended, cameraIsLive, !isCovered else { return .ignore }
        return isMeasuring ? .addPoint : .takePhoto
    }
}

extension LiveCamera {
    /// Whether the camera page listens for Camera Control and the volume buttons with the
    /// engine running now.
    public func listensForClicks(arKit: CaptureEventDelivery = CameraClick.arKitDelivery) -> Bool {
        CameraClick.listens(on: engine, arKit: arKit)
    }

    /// What a click does now (`CameraClick.action`), for the engine running now.
    public func clickAction(for phase: CameraClickPhase, isMeasuring: Bool, isCovered: Bool,
                            arKit: CaptureEventDelivery = CameraClick.arKitDelivery) -> CameraClickAction {
        guard listensForClicks(arKit: arKit) else { return .ignore }
        // Measuring needs depth; an engine without it has no **+** to press.
        return CameraClick.action(for: phase, isMeasuring: isMeasuring && canMeasure,
                                  cameraIsLive: isRunning, isCovered: isCovered)
    }
}
