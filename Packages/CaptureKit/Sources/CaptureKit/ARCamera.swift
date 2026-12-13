// SPDX-License-Identifier: MPL-2.0
#if os(iOS)
import ARKit
import AVFoundation
import CoreImage
import os
import RealityKit
import UIKit

/// The ARKit engine: an `ARView` with LiDAR scene depth and world tracking, so points can be
/// measured, the distance to the object is known, and photos record where they were taken from.
/// Create's goal Part uses it on LiDAR devices (docs/plans/create-camera.md). Over the camera
/// it draws the scene mesh (E1) and finds the object in focus (E2, `objectInFocus`).
@MainActor
public final class ARCamera: CameraEngine {
    public var kind: CameraEngineKind { .arKit }
    public var backend: CameraBackend { .lidar }
    public var canMeasure: Bool { true }
    public var needsCameraAccess: Bool { true }
    public var onReading: (@MainActor (CameraReading) -> Void)?

    /// Sees every frame on the session's queue (the main queue), for the debug recorder. Copy
    /// what's needed and return quickly: holding a frame starves ARKit of buffers.
    public var frameTap: (@MainActor (ARFrame) -> Void)?

    /// The object in focus, found about five times a second while `showsObjectInFocus`.
    public let objectInFocus = ObjectInFocusTracker()

    /// The depth overlay: the mesh and the object in focus. Off while measuring and for any
    /// goal but Part.
    public var showsDepthOverlay = true {
        didSet {
            objectInFocus.isEnabled = showsDepthOverlay
            updateMeshVisibility()
        }
    }

    /// The camera page is full screen: the mesh goes there if the frame rate drops below 30.
    public var isFullScreen = false {
        didSet { updateMeshVisibility() }
    }

    /// Time the overlay takes on the main actor each frame, against its 4 ms budget
    /// (device check D2).
    public private(set) var overlayBudget = OverlayBudget()
    public private(set) var frameRate = FrameRateGate()

    private var arView: ARView?
    private var delegate: FrameDelegate?
    private var markers: [AnchorEntity] = []
    private var renderer: DepthOverlayRenderer?
    private var isWarm = false
    private var lastMask: TimeInterval = 0
    private var lastMeshRefresh: TimeInterval = 0
    private var isFindingObject = false
    private var lastLog: TimeInterval = 0
    /// Every five seconds: frames a second and the overlay's time, for device check D2.
    private static let log = Logger(subsystem: "CaptureKit", category: "DepthOverlay")

    public init() {}

    /// Whether this device has LiDAR scene depth.
    public static var isSupported: Bool {
        #if targetEnvironment(simulator)
        false
        #else
        ARWorldTrackingConfiguration.isSupported && ARWorldTrackingConfiguration.supportsFrameSemantics(.sceneDepth)
        #endif
    }

    /// Whether ARKit builds a scene mesh here (LiDAR devices).
    public static var supportsSceneMesh: Bool {
        #if targetEnvironment(simulator)
        false
        #else
        ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh)
        #endif
    }

    public func start() async {
        let view = arView ?? makeARView()
        let configuration = ARWorldTrackingConfiguration()
        configuration.frameSemantics.insert(.sceneDepth)
        if ARWorldTrackingConfiguration.supportsFrameSemantics(.smoothedSceneDepth) {
            configuration.frameSemantics.insert(.smoothedSceneDepth)
        }
        if Self.supportsSceneMesh {
            configuration.sceneReconstruction = .mesh
        }
        configuration.environmentTexturing = .none
        // Stills from `captureHighResolutionFrame` come at this format's resolution.
        if let format = ARWorldTrackingConfiguration.recommendedVideoFormatForHighResolutionFrameCapturing {
            configuration.videoFormat = format
        }
        view.session.run(configuration)
    }

    public func stop() async {
        arView?.session.pause()
        objectInFocus.clear()
    }

    private func makeARView() -> ARView {
        let view = ARView(frame: .zero, cameraMode: .ar, automaticallyConfigureSession: false)
        view.renderOptions.insert(.disableMotionBlur)
        let delegate = FrameDelegate(
            onReading: { [weak self] reading in self?.onReading?(reading) },
            onFrame: { [weak self] frame in self?.handle(frame) },
            onMeshes: { [weak self] updated, removed in
                self?.renderer?.update(updated)
                self?.renderer?.remove(removed)
            }
        )
        view.session.delegate = delegate
        self.delegate = delegate
        renderer = Self.supportsSceneMesh ? DepthOverlayRenderer(arView: view) : nil
        arView = view
        return view
    }

    public func makePreviewView() -> UIView { arView ?? makeARView() }

    // MARK: Each frame

    private func handle(_ frame: ARFrame) {
        frameTap?(frame)
        let started = CACurrentMediaTime()
        defer { overlayBudget.add(CACurrentMediaTime() - started) }

        let (wasLow, wasWarm) = (frameRate.isLow, isWarm)
        frameRate.add(frameAt: frame.timestamp)
        isWarm = CameraPressure(thermalState: ProcessInfo.processInfo.thermalState).isElevated
        if frameRate.isLow != wasLow || isWarm != wasWarm { updateMeshVisibility() }
        if frame.timestamp - lastLog >= 5 {
            lastLog = frame.timestamp
            let fps = frameRate.framesPerSecond ?? 0, average = overlayBudget.average * 1000, worst = overlayBudget.worst * 1000
            Self.log.info("fps \(fps, format: .fixed(precision: 1)), overlay \(average, format: .fixed(precision: 2)) ms (worst \(worst, format: .fixed(precision: 2))), mesh \(self.renderer?.isShown == true ? "on" : "off"), thermal \(ProcessInfo.processInfo.thermalState.rawValue)")
        }
        guard showsDepthOverlay, let arView else { return }

        // Only while there's something to draw: each change redraws the overlay.
        if objectInFocus.object != nil, let display = displayTransform(for: frame, viewportSize: arView.bounds.size) {
            objectInFocus.projection = CameraProjection(
                imageSize: SIMD2(Int(frame.camera.imageResolution.width), Int(frame.camera.imageResolution.height)),
                intrinsics: frame.camera.intrinsics, cameraTransform: frame.camera.transform, display: .transform(display))
        }

        let eye = SIMD3(frame.camera.transform.columns.3.x, frame.camera.transform.columns.3.y, frame.camera.transform.columns.3.z)
        if let renderer, renderer.isShown, frame.timestamp - lastMeshRefresh > 0.5 {
            lastMeshRefresh = frame.timestamp
            renderer.refresh(eye: eye, object: objectInFocus.object?.box)
        }

        guard !isFindingObject, frame.timestamp - lastMask >= ObjectInFocusTracker.interval,
              case .normal = frame.camera.trackingState,
              let depth = frame.smoothedSceneDepth ?? frame.sceneDepth else { return }
        lastMask = frame.timestamp
        isFindingObject = true
        let resolution = frame.camera.imageResolution
        let copied = CameraFrame(timestamp: frame.timestamp, imageSize: SIMD2(Int(resolution.width), Int(resolution.height)),
                                 intrinsics: frame.camera.intrinsics, cameraTransform: frame.camera.transform,
                                 depth: ARFrameRecorder.depthMap(depth))
        let image = PixelBuffer(frame.capturedImage)
        let focus = objectInFocus.focusPoint
        Task { [weak self] in
            let found = await Task.detached(priority: .userInitiated) { () -> ObjectInFocus? in
                guard let mask = try? SubjectMask.foregroundInstances(in: image.buffer) else { return nil }
                return ObjectInFocus.locate(in: copied, mask: mask, focus: focus)
            }.value
            guard let self else { return }
            self.isFindingObject = false
            self.objectInFocus.apply(found)
        }
    }

    /// The mesh is the first work to shed when the phone throttles the camera, so tracking and
    /// depth keep what they can.
    private func updateMeshVisibility() {
        renderer?.isShown = showsDepthOverlay && !isWarm && !(isFullScreen && frameRate.isLow)
    }

    /// Normalized image to normalized view, for the view's current rotation.
    private func displayTransform(for frame: ARFrame, viewportSize: CGSize) -> CGAffineTransform? {
        guard viewportSize.width > 0, viewportSize.height > 0 else { return nil }
        if #available(iOS 27, *), let angle = arView?.session.viewRotationAngle, angle.isFinite {
            return frame.displayTransform(viewRotationAngle: angle, viewportSize: viewportSize)
        }
        return frame.displayTransform(for: interfaceOrientation, viewportSize: viewportSize)
    }

    private var interfaceOrientation: UIInterfaceOrientation {
        arView?.window?.windowScene?.effectiveGeometry.interfaceOrientation ?? .portrait
    }

    /// The normalized image point (0…1, y down, sensor orientation) under a view point.
    private func normalizedImagePoint(at viewPoint: CGPoint, in frame: ARFrame) -> CGPoint? {
        guard let arView, let display = displayTransform(for: frame, viewportSize: arView.bounds.size) else { return nil }
        let viewport = arView.bounds.size
        let normalizedView = CGPoint(x: viewPoint.x / viewport.width, y: viewPoint.y / viewport.height)
        let normalizedImage = normalizedView.applying(display.inverted())
        guard (0...1).contains(normalizedImage.x), (0...1).contains(normalizedImage.y) else { return nil }
        return normalizedImage
    }

    // MARK: Measuring

    public func depthPoint(at viewPoint: CGPoint) -> DepthPoint? {
        guard let arView, let frame = arView.session.currentFrame,
              let depth = frame.smoothedSceneDepth ?? frame.sceneDepth,
              let normalizedImage = normalizedImagePoint(at: viewPoint, in: frame) else { return nil }

        guard let meters = Self.sample(depth.depthMap, at: normalizedImage, as: Float32.self), meters > 0, meters.isFinite else { return nil }
        let confidence = depth.confidenceMap
            .flatMap { Self.sample($0, at: normalizedImage, as: UInt8.self) }
            .flatMap { DepthConfidence(rawValue: Int($0)) } ?? .low

        let resolution = frame.camera.imageResolution
        let pixel = SIMD2<Float>(Float(normalizedImage.x * resolution.width), Float(normalizedImage.y * resolution.height))
        let world = Measuring.unproject(pixel: pixel, depth: meters, intrinsics: frame.camera.intrinsics, cameraTransform: frame.camera.transform)
        return DepthPoint(world: world, cameraDistance: meters, confidence: confidence)
    }

    /// Shows a small dot at `point` on the AR view.
    public func addMarker(at point: DepthPoint) {
        guard let arView else { return }
        let anchor = AnchorEntity(world: point.world)
        anchor.addChild(ModelEntity(mesh: .generateSphere(radius: 0.0025), materials: [UnlitMaterial(color: .white)]))
        arView.scene.addAnchor(anchor)
        markers.append(anchor)
    }

    public func clearMarkers() {
        markers.forEach { $0.removeFromParent() }
        markers = []
    }

    static func sample<T>(_ buffer: CVPixelBuffer, at normalized: CGPoint, as: T.Type) -> T? {
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(buffer) else { return nil }
        let width = CVPixelBufferGetWidth(buffer), height = CVPixelBufferGetHeight(buffer)
        let x = min(width - 1, max(0, Int(normalized.x * CGFloat(width))))
        let y = min(height - 1, max(0, Int(normalized.y * CGFloat(height))))
        let row = base.advanced(by: y * CVPixelBufferGetBytesPerRow(buffer))
        return row.assumingMemoryBound(to: T.self)[x]
    }

    // MARK: The object in focus

    /// Moves the focus to the object under `viewPoint`. Returns whether there was depth there.
    @discardableResult
    public func focusObject(at viewPoint: CGPoint) -> Bool {
        guard let point = depthPoint(at: viewPoint) else { return false }
        objectInFocus.focus(on: point.world)
        return true
    }

    // MARK: Tap to focus (E6)

    /// Where the developer switch for tap to focus is kept. Off until device check D4 shows
    /// tracking holds while the lens refocuses.
    public static let tapToFocusKey = "developer.arTapToFocus"

    public static var tapToFocusEnabled: Bool { UserDefaults.standard.bool(forKey: tapToFocusKey) }

    /// Focuses the camera on what's under `viewPoint`, through ARKit's own capture device;
    /// `lock` holds focus there. Focus only: Apple warns that big exposure changes hurt
    /// tracking. Returns whether it did.
    @discardableResult
    public func focus(at viewPoint: CGPoint, lock: Bool) -> Bool {
        guard Self.tapToFocusEnabled, let frame = arView?.session.currentFrame,
              let point = normalizedImagePoint(at: viewPoint, in: frame),
              let device = ARWorldTrackingConfiguration.configurableCaptureDeviceForPrimaryCamera,
              device.isFocusPointOfInterestSupported else { return false }
        do {
            try device.lockForConfiguration()
            defer { device.unlockForConfiguration() }
            // The device's points of interest are in the sensor's landscape image, like ARKit's.
            device.focusPointOfInterest = point
            device.focusMode = !lock && device.isFocusModeSupported(.continuousAutoFocus) ? .continuousAutoFocus : .autoFocus
            return true
        } catch {
            return false
        }
    }

    /// Lets focus follow the scene again after a lock.
    public func unlockFocus() {
        guard let device = ARWorldTrackingConfiguration.configurableCaptureDeviceForPrimaryCamera,
              device.isFocusModeSupported(.continuousAutoFocus),
              (try? device.lockForConfiguration()) != nil else { return }
        device.focusMode = .continuousAutoFocus
        device.unlockForConfiguration()
    }

    // MARK: Photos

    /// A still from `captureHighResolutionFrame` (the latest frame if that fails), upright for
    /// the view's rotation, as HEIC; with where it was taken from and its depth to keep beside
    /// it: the still's own scene depth, else the latest regular frame's (device check D1).
    public func takePhoto() async throws -> EnginePhoto {
        guard let arView, let current = arView.session.currentFrame else { throw CameraEngineError.noImage }
        let center = depthPoint(at: CGPoint(x: arView.bounds.midX, y: arView.bounds.midY))?.world
        let transform = current.camera.transform

        let exif = photoOrientation
        let (image, depth): (CIImage, PhotoDepth?) = await withCheckedContinuation { continuation in
            arView.session.captureHighResolutionFrame { frame, _ in
                MainActor.assumeIsolated {
                    let latest = arView.session.currentFrame
                    let pixels = frame?.capturedImage ?? latest?.capturedImage
                    let image = pixels.map { CIImage(cvPixelBuffer: $0) } ?? CIImage.empty()
                    var depth = frame.flatMap { Self.photoDepth(of: $0, imageFrom: $0, orientation: exif, sameFrame: true) }
                    if depth == nil, let latest {
                        depth = Self.photoDepth(of: latest, imageFrom: frame ?? latest, orientation: exif, sameFrame: frame == nil)
                    }
                    continuation.resume(returning: (image, depth))
                }
            }
        }
        guard !image.extent.isEmpty else { throw CameraEngineError.noImage }
        let data = try await Task.detached {
            try Self.heic(image.oriented(exif))
        }.value
        return EnginePhoto(data: data, cameraTransform: transform, centerPoint: center, depth: depth)
    }

    /// `depthFrame`'s scene depth, with the intrinsics of `imageFrame` (the still) scaled from
    /// the depth frame's camera when the two resolutions differ.
    static func photoDepth(of depthFrame: ARFrame, imageFrom imageFrame: ARFrame,
                           orientation: CGImagePropertyOrientation, sameFrame: Bool) -> PhotoDepth? {
        guard let scene = sameFrame ? depthFrame.sceneDepth : (depthFrame.smoothedSceneDepth ?? depthFrame.sceneDepth) else { return nil }
        let map = ARFrameRecorder.depthMap(scene)
        let size = imageFrame.camera.imageResolution
        return PhotoDepth(map: map, imageSize: [Int(size.width), Int(size.height)],
                          intrinsics: imageFrame.camera.intrinsics, cameraTransform: depthFrame.camera.transform,
                          photoOrientation: Int(orientation.rawValue), sameFrame: sameFrame)
    }

    /// Upright for how the view is turned (iOS 27's view rotation angle, which follows the
    /// system's own rotation), else the interface orientation.
    private var photoOrientation: CGImagePropertyOrientation {
        if #available(iOS 27, *), let angle = arView?.session.viewRotationAngle,
           let orientation = CameraRotation.exifOrientation(forViewRotationAngle: Double(angle)) {
            return orientation
        }
        return Self.exifOrientation(for: interfaceOrientation)
    }

    nonisolated static func heic(_ image: CIImage) throws -> Data {
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        guard let data = CIContext().heifRepresentation(of: image, format: .RGBA8, colorSpace: space, options: [:]) else {
            throw CameraEngineError.noImage
        }
        return data
    }

    /// ARKit's images are in the sensor's landscape orientation.
    nonisolated static func exifOrientation(for orientation: UIInterfaceOrientation) -> CGImagePropertyOrientation {
        switch orientation {
        case .landscapeRight: .up
        case .landscapeLeft: .down
        case .portraitUpsideDown: .left
        default: .right
        }
    }
}

/// A camera image handed to Vision off the main actor. ARKit doesn't touch a frame's image
/// once delivered; only one is held at a time, so ARKit keeps its buffers.
private struct PixelBuffer: @unchecked Sendable {
    let buffer: CVPixelBuffer
    init(_ buffer: CVPixelBuffer) { self.buffer = buffer }
}

// MARK: - Frames

/// Hands each frame to the camera and reads what the indicators need (a few times a second)
/// without keeping the frame, so ARKit can reuse its buffers.
private final class FrameDelegate: NSObject, ARSessionDelegate {
    private let onReading: @MainActor (CameraReading) -> Void
    private let onFrame: @MainActor (ARFrame) -> Void
    private let onMeshes: @MainActor (_ updated: [ARMeshAnchor], _ removed: [ARMeshAnchor]) -> Void
    nonisolated(unsafe) private var lastUpdate: TimeInterval = 0

    init(onReading: @escaping @MainActor (CameraReading) -> Void, onFrame: @escaping @MainActor (ARFrame) -> Void,
         onMeshes: @escaping @MainActor ([ARMeshAnchor], [ARMeshAnchor]) -> Void) {
        self.onReading = onReading
        self.onFrame = onFrame
        self.onMeshes = onMeshes
    }

    // The session delivers on the main queue (no delegateQueue is set).

    nonisolated func session(_ session: ARSession, didAdd anchors: [ARAnchor]) {
        let meshes = anchors.compactMap { $0 as? ARMeshAnchor }
        guard !meshes.isEmpty else { return }
        let onMeshes = self.onMeshes
        MainActor.assumeIsolated { onMeshes(meshes, []) }
    }

    nonisolated func session(_ session: ARSession, didUpdate anchors: [ARAnchor]) {
        let meshes = anchors.compactMap { $0 as? ARMeshAnchor }
        guard !meshes.isEmpty else { return }
        let onMeshes = self.onMeshes
        MainActor.assumeIsolated { onMeshes(meshes, []) }
    }

    nonisolated func session(_ session: ARSession, didRemove anchors: [ARAnchor]) {
        let meshes = anchors.compactMap { $0 as? ARMeshAnchor }
        guard !meshes.isEmpty else { return }
        let onMeshes = self.onMeshes
        MainActor.assumeIsolated { onMeshes([], meshes) }
    }

    nonisolated func session(_ session: ARSession, didUpdate frame: ARFrame) {
        let onFrame = self.onFrame
        MainActor.assumeIsolated { onFrame(frame) }
        guard frame.timestamp - lastUpdate > 0.25 else { return }
        lastUpdate = frame.timestamp
        var reading = CameraReading(light: frame.lightEstimate.map { LightLevel(ambientIntensity: Double($0.ambientIntensity)) },
                                    pressure: CameraPressure(thermalState: ProcessInfo.processInfo.thermalState))
        switch frame.camera.trackingState {
        case .normal: reading.tracking = .normal
        case .limited: reading.tracking = .limited
        case .notAvailable: reading.tracking = .unavailable
        }
        if let depth = (frame.smoothedSceneDepth ?? frame.sceneDepth)?.depthMap {
            CVPixelBufferLockBaseAddress(depth, .readOnly)
            if let base = CVPixelBufferGetBaseAddress(depth) {
                let row = base.advanced(by: CVPixelBufferGetHeight(depth) / 2 * CVPixelBufferGetBytesPerRow(depth))
                let meters = row.assumingMemoryBound(to: Float32.self)[CVPixelBufferGetWidth(depth) / 2]
                reading.centerDistance = meters.isFinite && meters > 0 ? meters : nil
            }
            CVPixelBufferUnlockBaseAddress(depth, .readOnly)
        }
        let onReading = self.onReading
        MainActor.assumeIsolated { onReading(reading) }
    }
}
#endif
