// SPDX-License-Identifier: MPL-2.0
import Foundation
import simd
#if os(iOS)
import UIKit
#endif

/// What the person is capturing in Create (forge D-45): it decides which camera engine runs.
public enum CameraGoal: Sendable, Hashable, CaseIterable {
    /// A part made to fit: measuring, depth, the object in focus.
    case part
    /// Photos of an object's shape, for a model.
    case scan
    /// Apple's guided walk-around (Object Capture), which owns the camera while it runs.
    case walkAround
}

/// What the device's cameras can do.
public struct CameraHardware: Sendable, Hashable {
    public var hasBackCamera: Bool
    /// ARKit scene depth from the LiDAR scanner.
    public var hasLiDAR: Bool
    public var supportsObjectCapture: Bool

    public init(hasBackCamera: Bool, hasLiDAR: Bool, supportsObjectCapture: Bool = false) {
        self.hasBackCamera = hasBackCamera
        self.hasLiDAR = hasLiDAR && hasBackCamera
        self.supportsObjectCapture = supportsObjectCapture && hasBackCamera
    }

    public static let none = CameraHardware(hasBackCamera: false, hasLiDAR: false)
}

/// The camera engine that runs. Only one runs at a time: they all want the same camera.
/// Decided in docs/plans/create-camera.md (forge D-45's 2026-12-12 update).
public enum CameraEngineKind: Sendable, Hashable {
    /// `ARSession` with scene depth: measuring, the mesh, world tracking. No macro or lens choice.
    case arKit
    /// `AVCaptureSession`: full-resolution photos, macro, lenses, focus. No depth or tracking.
    case avFoundation
    /// `ObjectCaptureSession`, run by the app's walk-around flow; the live camera stays stopped.
    case objectCapture
    /// No camera: the Simulator, or no back camera.
    case none

    /// The engine for `goal` on `hardware`. Part measures, so it takes ARKit where there's LiDAR;
    /// Scan's photos want AVFoundation's lenses and macro; the walk-around is Object Capture's.
    public static func `for`(goal: CameraGoal, hardware: CameraHardware) -> CameraEngineKind {
        guard hardware.hasBackCamera else { return .none }
        switch goal {
        case .part: return hardware.hasLiDAR ? .arKit : .avFoundation
        case .scan: return .avFoundation
        case .walkAround: return hardware.supportsObjectCapture ? .objectCapture : .avFoundation
        }
    }

    /// What the app has always been told about the camera.
    public var backend: CameraBackend {
        switch self {
        case .arKit: .lidar
        case .avFoundation: .camera
        case .objectCapture, .none: .unavailable
        }
    }
}

/// The kind of camera the app is showing, as the Create screen has always asked.
public enum CameraBackend: Sendable, Equatable {
    /// Live depth: points can be measured, the distance to the object is known.
    case lidar
    /// A preview and full-resolution photos, without depth.
    case camera
    case unavailable
}

/// What an engine reads from its frames a few times a second.
public struct CameraReading: Sendable, Equatable {
    public var light: LightLevel?
    /// Meters to what's in the middle of the view (engines with depth).
    public var centerDistance: Float?
    public var tracking: CaptureConditions.Tracking
    public var pressure: CameraPressure

    public init(light: LightLevel? = nil, centerDistance: Float? = nil, tracking: CaptureConditions.Tracking = .unavailable,
                pressure: CameraPressure = .nominal) {
        self.light = light
        self.centerDistance = centerDistance
        self.tracking = tracking
        self.pressure = pressure
    }
}

/// A photo an engine took, with where it was taken from when the engine tracks the camera.
public struct EnginePhoto: Sendable {
    /// HEIC (or the camera's own format) data.
    public var data: Data
    /// Camera to world, when the engine tracks the camera.
    public var cameraTransform: simd_float4x4?
    /// The world point in the middle of the view, from depth, when there is depth there.
    public var centerPoint: SIMD3<Float>?
    /// Depth to keep beside the photo (ARKit's stills). AVFoundation's photos carry theirs
    /// inside `data` instead (`PhotoDepth.embeddedDepthSize(in:)`).
    public var depth: PhotoDepth?

    public init(data: Data, cameraTransform: simd_float4x4? = nil, centerPoint: SIMD3<Float>? = nil, depth: PhotoDepth? = nil) {
        self.data = data
        self.cameraTransform = cameraTransform
        self.centerPoint = centerPoint
        self.depth = depth
    }
}

/// One way of running the camera: ARKit, AVFoundation, or frames from a recording or code
/// (`FakeCameraEngine`), so tests and previews run without a camera. `LiveCamera` holds one
/// at a time and is what the app talks to.
@MainActor
public protocol CameraEngine: AnyObject {
    var kind: CameraEngineKind { get }
    /// What the app is told; a fake with depth says `.lidar`.
    var backend: CameraBackend { get }
    /// Whether it can place points from depth.
    var canMeasure: Bool { get }
    /// Whether starting it needs the person's camera permission.
    var needsCameraAccess: Bool { get }
    /// Called with what the frames show, a few times a second while running.
    var onReading: (@MainActor (CameraReading) -> Void)? { get set }

    func start() async
    /// Returns once the engine has let go of the camera, so the next can start.
    func stop() async
    func takePhoto() async throws -> EnginePhoto
    /// The point under `viewPoint` (in the preview view's coordinates), from depth.
    func depthPoint(at viewPoint: CGPoint) -> DepthPoint?
    func addMarker(at point: DepthPoint)
    func clearMarkers()
    /// Focuses (and, where the engine can, exposes) on what's under `viewPoint`, in the
    /// preview view's coordinates; `lock` holds focus and exposure there for a series of photos.
    /// Returns whether the engine did, so the page shows the focus square only then.
    func focus(at viewPoint: CGPoint, lock: Bool) -> Bool
    /// Lets focus and exposure follow the scene again after a lock.
    func unlockFocus()
    /// Lens, macro and focus-lock state, for engines with a choice of lens (AVFoundation).
    var photoControls: PhotoControls? { get }

    #if os(iOS)
    /// The view that shows this engine's camera; `LiveCamera` puts it in the preview.
    func makePreviewView() -> UIView
    #endif
}

extension CameraEngine {
    public func focus(at viewPoint: CGPoint, lock: Bool) -> Bool { false }
    public func unlockFocus() {}
    public var photoControls: PhotoControls? { nil }
}

public enum CameraEngineError: Error, Sendable {
    case notRunning, noImage
}

/// An engine for when there's no camera: nothing starts, nothing is measured.
@MainActor
final class UnavailableCameraEngine: CameraEngine {
    let kind: CameraEngineKind
    init(kind: CameraEngineKind = .none) { self.kind = kind }
    var backend: CameraBackend { kind.backend }
    var canMeasure: Bool { false }
    var needsCameraAccess: Bool { false }
    var onReading: (@MainActor (CameraReading) -> Void)?
    func start() async {}
    func stop() async {}
    func takePhoto() async throws -> EnginePhoto { throw CameraEngineError.notRunning }
    func depthPoint(at viewPoint: CGPoint) -> DepthPoint? { nil }
    func addMarker(at point: DepthPoint) {}
    func clearMarkers() {}
    #if os(iOS)
    func makePreviewView() -> UIView { UIView() }
    #endif
}
