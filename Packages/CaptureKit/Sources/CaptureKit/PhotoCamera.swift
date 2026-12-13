// SPDX-License-Identifier: MPL-2.0
#if os(iOS)
import AVFoundation
import UIKit

/// The AVFoundation engine: a capture session's preview and full-resolution photos, with the
/// light read from the camera's ISO. No depth or tracking. Create's goal Scan uses it for photos,
/// and every goal does on devices without LiDAR (docs/plans/create-camera.md).
@MainActor
public final class PhotoCamera: CameraEngine {
    public var kind: CameraEngineKind { .avFoundation }
    public var backend: CameraBackend { .camera }
    public var canMeasure: Bool { false }
    public var needsCameraAccess: Bool { true }
    public var onReading: (@MainActor (CameraReading) -> Void)?

    private let pipeline = VideoPipeline()
    private var lightTimer: Timer?

    public init() {}

    /// Whether this device has a back camera.
    public static var isSupported: Bool {
        #if targetEnvironment(simulator)
        false
        #else
        AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) != nil
        #endif
    }

    public func start() async {
        let pipeline = self.pipeline
        await Task.detached { pipeline.start() }.value
        onReading?(CameraReading())
        lightTimer?.invalidate()
        lightTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, let fraction = self.pipeline.isoFraction() else { return }
                self.onReading?(CameraReading(light: LightLevel(isoFraction: fraction)))
            }
        }
    }

    public func stop() async {
        lightTimer?.invalidate()
        lightTimer = nil
        let pipeline = self.pipeline
        await Task.detached { pipeline.stop() }.value
    }

    public func makePreviewView() -> UIView { pipeline.makePreviewView() }

    public func takePhoto() async throws -> EnginePhoto {
        EnginePhoto(data: try await pipeline.capturePhoto())
    }

    public func depthPoint(at viewPoint: CGPoint) -> DepthPoint? { nil }
    public func addMarker(at point: DepthPoint) {}
    public func clearMarkers() {}
}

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
                guard session.isRunning else { return continuation.resume(throwing: CameraEngineError.notRunning) }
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
        else { result = .failure(CameraEngineError.noImage) }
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
