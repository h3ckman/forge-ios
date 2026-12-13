// SPDX-License-Identifier: MPL-2.0
#if os(iOS)
import ARKit
import CoreImage
import Observation

/// Records an `ARCamera`'s frames for a few seconds into a `FrameRecording` folder: the image,
/// LiDAR depth and confidence, intrinsics and pose, ten frames a second. A debug tool: Alex
/// records his own parts on his iPhone so the fake engine can replay them
/// (docs/plans/create-camera.md, E0). Images keep no metadata.
@MainActor @Observable
public final class ARFrameRecorder {
    public enum State: Equatable, Sendable {
        case idle
        case recording(frames: Int, secondsLeft: Int)
        case saving
        case finished(URL, frames: Int)
        case failed(String)
    }

    public private(set) var state = State.idle
    public let framesPerSecond: Double

    @ObservationIgnored private weak var camera: ARCamera?
    @ObservationIgnored private var output: Output?
    @ObservationIgnored private var started: TimeInterval?
    @ObservationIgnored private var lastFrame: TimeInterval = 0
    @ObservationIgnored private var seconds: Double = 0
    @ObservationIgnored private var frames = 0
    @ObservationIgnored private let context = CIContext()

    public init(framesPerSecond: Double = 10) {
        self.framesPerSecond = framesPerSecond
    }

    public var isRecording: Bool {
        if case .recording = state { true } else { false }
    }

    /// Starts recording `camera` for `seconds` into a new folder `directory`.
    public func record(_ camera: ARCamera, seconds: Double, into directory: URL) {
        guard !isRecording else { return }
        do {
            output = Output(writer: try FrameRecordingWriter(directory: directory, source: "arkit"))
        } catch {
            state = .failed(error.localizedDescription)
            return
        }
        self.camera = camera
        self.seconds = seconds
        started = nil
        lastFrame = 0
        frames = 0
        state = .recording(frames: 0, secondsLeft: Int(seconds.rounded(.up)))
        camera.frameTap = { [weak self] frame in self?.take(frame) }
    }

    /// Stops early and keeps what was recorded.
    public func finish() {
        guard isRecording, let output else { return }
        camera?.frameTap = nil
        camera = nil
        self.output = nil
        state = .saving
        let count = frames
        Task {
            let result = await output.finish()
            switch result {
            case .success(let url): state = .finished(url, frames: count)
            case .failure(let error): state = .failed(error.localizedDescription)
            }
        }
    }

    private func take(_ frame: ARFrame) {
        guard let output else { return }
        let first = started ?? frame.timestamp
        started = first
        let elapsed = frame.timestamp - first
        if elapsed >= seconds { return finish() }
        guard frames == 0 || frame.timestamp - lastFrame >= 1 / framesPerSecond - 0.005 else { return }
        lastFrame = frame.timestamp

        // Copy what's needed now, so ARKit gets its buffers back; encode off the main thread.
        let depth = (frame.smoothedSceneDepth ?? frame.sceneDepth).map(Self.depthMap)
        let resolution = frame.camera.imageResolution
        let recorded = CameraFrame(timestamp: frame.timestamp, imageSize: SIMD2(Int(resolution.width), Int(resolution.height)),
                                   intrinsics: frame.camera.intrinsics, cameraTransform: frame.camera.transform, depth: depth)
        // Skips a frame rather than piling up full-size images when encoding falls behind.
        guard output.hasRoom else { return }
        let source = CIImage(cvPixelBuffer: frame.capturedImage)
        guard let image = context.createCGImage(source, from: source.extent) else { return }
        output.append(recorded, image: image)
        frames += 1
        state = .recording(frames: frames, secondsLeft: Int((seconds - elapsed).rounded(.up)))
    }

    private static func depthMap(_ depth: ARDepthData) -> DepthMap {
        let (meters, width, height) = copy(depth.depthMap, as: Float32.self)
        let confidence = depth.confidenceMap.map { copy($0, as: UInt8.self).0 }
        return DepthMap(width: width, height: height, meters: meters, confidence: confidence)
    }

    private static func copy<T: Numeric>(_ buffer: CVPixelBuffer, as: T.Type) -> ([T], Int, Int) {
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        let width = CVPixelBufferGetWidth(buffer), height = CVPixelBufferGetHeight(buffer)
        guard let base = CVPixelBufferGetBaseAddress(buffer) else { return ([T](repeating: 0, count: width * height), width, height) }
        let stride = CVPixelBufferGetBytesPerRow(buffer)
        var values = [T]()
        values.reserveCapacity(width * height)
        for y in 0..<height {
            values.append(contentsOf: UnsafeBufferPointer(start: base.advanced(by: y * stride).assumingMemoryBound(to: T.self), count: width))
        }
        return (values, width, height)
    }

    /// The writer, used only on its own queue.
    private final class Output: @unchecked Sendable {
        private let writer: FrameRecordingWriter
        private let queue = DispatchQueue(label: "CaptureKit.frame-recorder", qos: .utility)
        private var error: (any Error)?
        private let lock = NSLock()
        private var pending = 0

        init(writer: FrameRecordingWriter) { self.writer = writer }

        /// Fewer than a handful of frames wait to be written.
        var hasRoom: Bool { lock.withLock { pending < 6 } }

        func append(_ frame: CameraFrame, image: CGImage) {
            lock.withLock { pending += 1 }
            queue.async { [self] in
                defer { lock.withLock { pending -= 1 } }
                guard error == nil else { return }
                do { try writer.append(frame, image: image) } catch { self.error = error }
            }
        }

        func finish() async -> Result<URL, any Error> {
            await withCheckedContinuation { continuation in
                queue.async { [self] in
                    if let error { return continuation.resume(returning: .failure(error)) }
                    do {
                        try writer.finish()
                        continuation.resume(returning: .success(writer.directory))
                    } catch {
                        continuation.resume(returning: .failure(error))
                    }
                }
            }
        }
    }
}
#endif
