// SPDX-License-Identifier: MPL-2.0
#if os(iOS)
import ARKit
import AVFoundation
import CoreImage
import Observation
import RealityKit
import SwiftUI  // ObjectCaptureSession is in the RealityKit + SwiftUI overlay
import UIKit

/// The Create tab's live camera (forge D-45): one object whatever the hardware.
/// - **LiDAR** (`.lidar`): an ARKit session with scene depth, so points can be measured, the
///   distance to the object is known, and photos record where they were taken from.
/// - **Camera** (`.camera`): AVFoundation preview and full-resolution photos; light from ISO.
/// - **Unavailable**: the Simulator, or no back camera. The app shows a placeholder and keeps
///   describing, typing measurements, and importing (D-36).
@MainActor @Observable
public final class LiveCamera {
    public enum Backend: Sendable, Equatable {
        case lidar, camera, unavailable
    }

    public enum Access: Sendable, Equatable {
        case unknown, granted, denied
    }

    public let backend: Backend
    public private(set) var access: Access = .unknown
    public private(set) var conditions = CaptureConditions()
    public private(set) var isRunning = false

    /// Tap-to-measure needs real depth.
    public var canMeasure: Bool { backend == .lidar }

    /// Whether this device can run a guided Object Capture session.
    public static var supportsObjectCapture: Bool {
        #if targetEnvironment(simulator)
        false
        #else
        ObjectCaptureSession.isSupported
        #endif
    }

    @ObservationIgnored private var arView: ARView?
    @ObservationIgnored private var arDelegate: FrameDelegate?
    @ObservationIgnored private var video: VideoPipeline?
    @ObservationIgnored private var lightTimer: Timer?
    @ObservationIgnored private var markers: [AnchorEntity] = []

    public init(backend: Backend = LiveCamera.detectBackend()) {
        self.backend = backend
    }

    /// LiDAR where the device has it, otherwise the back camera, otherwise nothing.
    public static func detectBackend() -> Backend {
        #if targetEnvironment(simulator)
        return .unavailable
        #else
        if ARWorldTrackingConfiguration.isSupported, ARWorldTrackingConfiguration.supportsFrameSemantics(.sceneDepth) {
            return .lidar
        }
        if AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) != nil {
            return .camera
        }
        return .unavailable
        #endif
    }

    // MARK: Running

    /// Asks for camera access if needed, then starts the preview.
    public func start() async {
        guard backend != .unavailable, !isRunning else { return }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: access = .granted
        case .notDetermined: access = await AVCaptureDevice.requestAccess(for: .video) ? .granted : .denied
        default: access = .denied
        }
        guard access == .granted else { return }
        switch backend {
        case .lidar: startAR()
        case .camera: await startVideo()
        case .unavailable: return
        }
        isRunning = true
    }

    /// Stops the camera (leaving the tab, or before Object Capture takes it over).
    public func stop() {
        guard isRunning else { return }
        arView?.session.pause()
        if let video { Task.detached { video.stop() } }
        lightTimer?.invalidate()
        lightTimer = nil
        isRunning = false
    }

    private func startAR() {
        let view = arView ?? makeARView()
        let configuration = ARWorldTrackingConfiguration()
        configuration.frameSemantics.insert(.sceneDepth)
        if ARWorldTrackingConfiguration.supportsFrameSemantics(.smoothedSceneDepth) {
            configuration.frameSemantics.insert(.smoothedSceneDepth)
        }
        configuration.environmentTexturing = .none
        view.session.run(configuration)
    }

    private func makeARView() -> ARView {
        let view = ARView(frame: .zero, cameraMode: .ar, automaticallyConfigureSession: false)
        view.renderOptions.insert(.disableMotionBlur)
        let delegate = FrameDelegate { [weak self] values in self?.update(with: values) }
        view.session.delegate = delegate
        arDelegate = delegate
        arView = view
        return view
    }

    private func update(with values: FrameDelegate.Values) {
        conditions.light = values.ambientIntensity.map { LightLevel(ambientIntensity: $0) }
        conditions.centerDistance = values.centerDepth
        conditions.tracking = values.tracking
    }

    private func startVideo() async {
        let pipeline = video ?? VideoPipeline()
        video = pipeline
        await Task.detached { pipeline.start() }.value
        conditions.tracking = .unavailable
        lightTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, let fraction = self.video?.isoFraction() else { return }
                self.conditions.light = LightLevel(isoFraction: fraction)
            }
        }
    }

    // MARK: The preview

    /// The view that shows the camera: the AR view with LiDAR, a preview layer otherwise.
    func makePreviewView() -> UIView {
        switch backend {
        case .lidar: return arView ?? makeARView()
        case .camera:
            let pipeline = video ?? VideoPipeline()
            video = pipeline
            return pipeline.makePreviewView()
        case .unavailable: return UIView()
        }
    }

    // MARK: Measuring

    /// The point under `viewPoint` (in the preview view's coordinates), from LiDAR depth.
    /// `nil` without LiDAR, before the first depth frame, or where depth is missing.
    public func depthPoint(at viewPoint: CGPoint) -> DepthPoint? {
        guard let arView, let frame = arView.session.currentFrame,
              let depth = frame.smoothedSceneDepth ?? frame.sceneDepth else { return nil }
        let viewport = arView.bounds.size
        guard viewport.width > 0, viewport.height > 0 else { return nil }
        let orientation = arView.window?.windowScene?.effectiveGeometry.interfaceOrientation ?? .portrait
        let normalizedView = CGPoint(x: viewPoint.x / viewport.width, y: viewPoint.y / viewport.height)
        let normalizedImage = normalizedView.applying(frame.displayTransform(for: orientation, viewportSize: viewport).inverted())
        guard (0...1).contains(normalizedImage.x), (0...1).contains(normalizedImage.y) else { return nil }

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

    /// Starts a new capture: no photos counted, no coverage, no markers.
    public func resetCapture() {
        conditions.coverage = AngleCoverage()
        conditions.photoCount = 0
        clearMarkers()
    }

    public func clearMarkers() {
        markers.forEach { $0.removeFromParent() }
        markers = []
    }

    private static func sample<T>(_ buffer: CVPixelBuffer, at normalized: CGPoint, as: T.Type) -> T? {
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(buffer) else { return nil }
        let width = CVPixelBufferGetWidth(buffer), height = CVPixelBufferGetHeight(buffer)
        let x = min(width - 1, max(0, Int(normalized.x * CGFloat(width))))
        let y = min(height - 1, max(0, Int(normalized.y * CGFloat(height))))
        let row = base.advanced(by: y * CVPixelBufferGetBytesPerRow(buffer))
        return row.assumingMemoryBound(to: T.self)[x]
    }

    // MARK: Photos

    public enum PhotoError: Error { case notRunning, noImage }

    /// Takes a photo and returns it as HEIC data. With LiDAR it also records the direction
    /// it was taken from, for the coverage indicator.
    public func takePhoto() async throws -> Data {
        guard isRunning else { throw PhotoError.notRunning }
        let data: Data
        switch backend {
        case .lidar: data = try await takeARPhoto()
        case .camera:
            guard let video else { throw PhotoError.notRunning }
            data = try await video.capturePhoto()
        case .unavailable: throw PhotoError.notRunning
        }
        conditions.photoCount += 1
        return data
    }

    private func takeARPhoto() async throws -> Data {
        guard let arView, let current = arView.session.currentFrame else { throw PhotoError.noImage }
        if conditions.coverage.center == nil {
            let center = depthPoint(at: CGPoint(x: arView.bounds.midX, y: arView.bounds.midY))?.world
                ?? Self.pointAhead(of: current.camera.transform, meters: 0.3)
            conditions.coverage.setCenter(center)
        }
        let position = current.camera.transform.columns.3
        conditions.coverage.add(cameraPosition: SIMD3(position.x, position.y, position.z))

        let orientation = arView.window?.windowScene?.effectiveGeometry.interfaceOrientation ?? .portrait
        let image: CIImage = await withCheckedContinuation { continuation in
            arView.session.captureHighResolutionFrame { frame, _ in
                let buffer = frame?.capturedImage
                MainActor.assumeIsolated {
                    let pixels = buffer ?? arView.session.currentFrame?.capturedImage
                    continuation.resume(returning: pixels.map { CIImage(cvPixelBuffer: $0) } ?? CIImage.empty())
                }
            }
        }
        guard !image.extent.isEmpty else { throw PhotoError.noImage }
        return try await Task.detached {
            try Self.heic(image.oriented(Self.exifOrientation(for: orientation)))
        }.value
    }

    nonisolated private static func heic(_ image: CIImage) throws -> Data {
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        guard let data = CIContext().heifRepresentation(of: image, format: .RGBA8, colorSpace: space, options: [:]) else {
            throw PhotoError.noImage
        }
        return data
    }

    /// ARKit's images are in the sensor's landscape orientation.
    nonisolated private static func exifOrientation(for orientation: UIInterfaceOrientation) -> CGImagePropertyOrientation {
        switch orientation {
        case .landscapeRight: .up
        case .landscapeLeft: .down
        case .portraitUpsideDown: .left
        default: .right
        }
    }

    private static func pointAhead(of transform: simd_float4x4, meters: Float) -> SIMD3<Float> {
        let p = transform * SIMD4<Float>(0, 0, -meters, 1)
        return SIMD3(p.x, p.y, p.z)
    }
}

// MARK: - ARKit frames

/// Reads what the indicators need from each frame (a few times a second) without keeping
/// the frame, so ARKit can reuse its buffers.
private final class FrameDelegate: NSObject, ARSessionDelegate {
    struct Values: Sendable {
        var ambientIntensity: Double?
        var centerDepth: Float?
        var tracking: CaptureConditions.Tracking
    }

    private let onUpdate: @MainActor (Values) -> Void
    nonisolated(unsafe) private var lastUpdate: TimeInterval = 0

    init(onUpdate: @escaping @MainActor (Values) -> Void) {
        self.onUpdate = onUpdate
    }

    nonisolated func session(_ session: ARSession, didUpdate frame: ARFrame) {
        guard frame.timestamp - lastUpdate > 0.25 else { return }
        lastUpdate = frame.timestamp
        var values = Values(ambientIntensity: frame.lightEstimate.map { Double($0.ambientIntensity) }, centerDepth: nil, tracking: .unavailable)
        switch frame.camera.trackingState {
        case .normal: values.tracking = .normal
        case .limited: values.tracking = .limited
        case .notAvailable: values.tracking = .unavailable
        }
        if let depth = (frame.smoothedSceneDepth ?? frame.sceneDepth)?.depthMap {
            CVPixelBufferLockBaseAddress(depth, .readOnly)
            if let base = CVPixelBufferGetBaseAddress(depth) {
                let row = base.advanced(by: CVPixelBufferGetHeight(depth) / 2 * CVPixelBufferGetBytesPerRow(depth))
                let meters = row.assumingMemoryBound(to: Float32.self)[CVPixelBufferGetWidth(depth) / 2]
                values.centerDepth = meters.isFinite && meters > 0 ? meters : nil
            }
            CVPixelBufferUnlockBaseAddress(depth, .readOnly)
        }
        // The session delivers on the main queue (no delegateQueue is set).
        let onUpdate = self.onUpdate
        MainActor.assumeIsolated { onUpdate(values) }
    }
}

// MARK: - AVFoundation

/// The camera without ARKit: a capture session, its preview layer, and photo output. Every
/// call into AVFoundation happens on `queue`, except creating the preview layer.
private final class VideoPipeline: NSObject, @unchecked Sendable, AVCapturePhotoCaptureDelegate {
    private let session = AVCaptureSession()
    private let output = AVCapturePhotoOutput()
    private let queue = DispatchQueue(label: "CaptureKit.video")
    private var device: AVCaptureDevice?
    private var configured = false
    private var pending: [Int64: CheckedContinuation<Data, any Error>] = [:]

    func start() {
        queue.sync {
            if !configured { configure() }
            if !session.isRunning { session.startRunning() }
        }
    }

    func stop() {
        queue.sync { if session.isRunning { session.stopRunning() } }
    }

    private func configure() {
        configured = true
        session.beginConfiguration()
        session.sessionPreset = .photo
        if let camera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
           let input = try? AVCaptureDeviceInput(device: camera), session.canAddInput(input) {
            session.addInput(input)
            device = camera
        }
        if session.canAddOutput(output) {
            session.addOutput(output)
            output.maxPhotoQualityPrioritization = .quality
        }
        session.commitConfiguration()
    }

    @MainActor func makePreviewView() -> UIView {
        let view = PreviewView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        return view
    }

    /// The current ISO as a share of the format's maximum.
    func isoFraction() -> Double? {
        guard let device else { return nil }
        let maxISO = device.activeFormat.maxISO
        return maxISO > 0 ? Double(device.iso / maxISO) : nil
    }

    func capturePhoto() async throws -> Data {
        try await withCheckedThrowingContinuation { continuation in
            queue.async { [self] in
                let settings = output.availablePhotoCodecTypes.contains(.hevc)
                    ? AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.hevc])
                    : AVCapturePhotoSettings()
                settings.photoQualityPrioritization = .quality
                pending[settings.uniqueID] = continuation
                output.capturePhoto(with: settings, delegate: self)
            }
        }
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: (any Error)?) {
        let id = photo.resolvedSettings.uniqueID
        let result: Result<Data, any Error>
        if let error { result = .failure(error) }
        else if let data = photo.fileDataRepresentation() { result = .success(data) }
        else { result = .failure(LiveCamera.PhotoError.noImage) }
        queue.async { [self] in
            pending.removeValue(forKey: id)?.resume(with: result)
        }
    }
}

private final class PreviewView: UIView {
    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
    var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
}
#endif
