// SPDX-License-Identifier: MPL-2.0
#if os(iOS)
import ARKit
import CoreImage
import RealityKit
import UIKit

/// The ARKit engine: an `ARView` with LiDAR scene depth and world tracking, so points can be
/// measured, the distance to the object is known, and photos record where they were taken from.
/// Create's goal Part uses it on LiDAR devices (docs/plans/create-camera.md).
@MainActor
public final class ARCamera: CameraEngine {
    public var kind: CameraEngineKind { .arKit }
    public var backend: CameraBackend { .lidar }
    public var canMeasure: Bool { true }
    public var needsCameraAccess: Bool { true }
    public var onReading: (@MainActor (CameraReading) -> Void)?

    /// Sees every frame on the session's queue (the main queue), for the debug recorder. Copy
    /// what's needed and return quickly: holding a frame starves ARKit of buffers.
    public var frameTap: (@MainActor (ARFrame) -> Void)? {
        didSet { delegate?.frameTap = frameTap }
    }

    private var arView: ARView?
    private var delegate: FrameDelegate?
    private var markers: [AnchorEntity] = []

    public init() {}

    /// Whether this device has LiDAR scene depth.
    public static var isSupported: Bool {
        #if targetEnvironment(simulator)
        false
        #else
        ARWorldTrackingConfiguration.isSupported && ARWorldTrackingConfiguration.supportsFrameSemantics(.sceneDepth)
        #endif
    }

    public func start() async {
        let view = arView ?? makeARView()
        let configuration = ARWorldTrackingConfiguration()
        configuration.frameSemantics.insert(.sceneDepth)
        if ARWorldTrackingConfiguration.supportsFrameSemantics(.smoothedSceneDepth) {
            configuration.frameSemantics.insert(.smoothedSceneDepth)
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
    }

    private func makeARView() -> ARView {
        let view = ARView(frame: .zero, cameraMode: .ar, automaticallyConfigureSession: false)
        view.renderOptions.insert(.disableMotionBlur)
        let delegate = FrameDelegate { [weak self] reading in self?.onReading?(reading) }
        delegate.frameTap = frameTap
        view.session.delegate = delegate
        self.delegate = delegate
        arView = view
        return view
    }

    public func makePreviewView() -> UIView { arView ?? makeARView() }

    // MARK: Measuring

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

    // MARK: Photos

    /// A still from `captureHighResolutionFrame` (the latest frame if that fails), upright for
    /// the interface orientation, as HEIC; with where it was taken from and its depth to keep
    /// beside it: the still's own scene depth, else the latest regular frame's (device check D1).
    public func takePhoto() async throws -> EnginePhoto {
        guard let arView, let current = arView.session.currentFrame else { throw CameraEngineError.noImage }
        let center = depthPoint(at: CGPoint(x: arView.bounds.midX, y: arView.bounds.midY))?.world
        let transform = current.camera.transform

        let orientation = arView.window?.windowScene?.effectiveGeometry.interfaceOrientation ?? .portrait
        let exif = Self.exifOrientation(for: orientation)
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

// MARK: - Frames

/// Reads what the indicators need from each frame (a few times a second) without keeping
/// the frame, so ARKit can reuse its buffers.
private final class FrameDelegate: NSObject, ARSessionDelegate {
    private let onReading: @MainActor (CameraReading) -> Void
    nonisolated(unsafe) var frameTap: (@MainActor (ARFrame) -> Void)?
    nonisolated(unsafe) private var lastUpdate: TimeInterval = 0

    init(onReading: @escaping @MainActor (CameraReading) -> Void) {
        self.onReading = onReading
    }

    nonisolated func session(_ session: ARSession, didUpdate frame: ARFrame) {
        // The session delivers on the main queue (no delegateQueue is set).
        if let frameTap { MainActor.assumeIsolated { frameTap(frame) } }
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
