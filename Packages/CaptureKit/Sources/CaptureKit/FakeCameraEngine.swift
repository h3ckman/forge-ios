// SPDX-License-Identifier: MPL-2.0
import Foundation
import simd
#if os(iOS)
import UIKit
#endif

/// A camera engine that plays frames instead of using a camera: `SyntheticFrames` or a
/// `FrameRecording` from a device. Tests and previews use it through `LiveCamera(engine:)`.
/// With depth in its frames it measures like the ARKit engine (same unprojection); its preview
/// shows each frame's image turned upright and filling the view.
@MainActor
public final class FakeCameraEngine: CameraEngine {
    public let source: any CameraFrameSource
    public let framesPerSecond: Double
    public private(set) var current: CameraFrame?
    public private(set) var index = 0
    public private(set) var isRunning = false
    public private(set) var markers: [DepthPoint] = []
    public var onReading: (@MainActor (CameraReading) -> Void)?
    /// The preview's size, for mapping view points onto the image; the preview sets it.
    /// Until then, the image's upright size at one point per pixel.
    public var viewSize: CGSize?

    private var player: Task<Void, Never>?
    #if os(iOS)
    private weak var preview: UIImageView?
    #endif

    /// - Parameters:
    ///   - source: the frames, played in order and round again.
    ///   - framesPerSecond: how fast `start()` plays them; 0 holds the first frame.
    public init(source: any CameraFrameSource = SyntheticFrames.orbit(), framesPerSecond: Double = 10) {
        self.source = source
        self.framesPerSecond = framesPerSecond
        current = source.count > 0 ? try? source.frame(at: 0) : nil
    }

    public var kind: CameraEngineKind { current?.depth == nil ? .avFoundation : .arKit }
    public var backend: CameraBackend { source.count == 0 ? .unavailable : kind.backend }
    public var canMeasure: Bool { current?.depth != nil }
    public var needsCameraAccess: Bool { false }

    public func start() async {
        guard !isRunning, source.count > 0 else { return }
        isRunning = true
        report()
        guard framesPerSecond > 0 else { return }
        let interval = 1 / framesPerSecond
        player = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(interval))
                guard !Task.isCancelled, let self else { return }
                await self.advance()
            }
        }
    }

    public func stop() async {
        player?.cancel()
        player = nil
        isRunning = false
    }

    /// Moves to the next frame (round to the first after the last), loading it off the main actor.
    public func advance() async {
        guard source.count > 0 else { return }
        let next = (index + 1) % source.count
        let source = self.source
        guard let frame = await Task.detached(operation: { try? source.frame(at: next) }).value,
              !Task.isCancelled else { return }  // stopped while it loaded
        index = next
        current = frame
        report()
    }

    private func report() {
        #if os(iOS)
        preview?.image = current.flatMap(Self.uiImage)
        #endif
        guard let current else { return }
        onReading?(CameraReading(light: .good, centerDistance: current.centerDistance, tracking: .normal))
    }

    public func depthPoint(at viewPoint: CGPoint) -> DepthPoint? {
        guard let current else { return nil }
        let size = viewSize ?? FrameDisplay.shownSize(imageSize: current.imageSize)
        guard let point = FrameDisplay.normalizedImagePoint(forView: viewPoint, viewSize: size, imageSize: current.imageSize) else { return nil }
        return current.depthPoint(atNormalizedImage: point)
    }

    public func takePhoto() async throws -> EnginePhoto {
        guard isRunning, let current else { throw CameraEngineError.notRunning }
        guard let image = current.image else { throw CameraEngineError.noImage }
        let data = try await Task.detached { try Self.encode(image) }.value
        return EnginePhoto(data: data, cameraTransform: current.depth == nil ? nil : current.cameraTransform,
                           centerPoint: current.depthPoint(atNormalizedImage: [0.5, 0.5])?.world,
                           depth: PhotoDepth(frame: current))
    }

    public func addMarker(at point: DepthPoint) { markers.append(point) }
    public func clearMarkers() { markers = [] }

    nonisolated private static func encode(_ image: FrameImage) throws -> Data {
        #if canImport(ImageIO)
        guard let cgImage = FrameImageCoding.cgImage(image) else { throw CameraEngineError.noImage }
        let url = try FrameImageCoding.writePhoto(cgImage, to: FileManager.default.temporaryDirectory.appending(path: "fake-\(UUID().uuidString)"))
        defer { try? FileManager.default.removeItem(at: url) }
        return try Data(contentsOf: url)
        #else
        throw CameraEngineError.noImage
        #endif
    }

    #if os(iOS)
    public func makePreviewView() -> UIView {
        let view = FramePreviewView { [weak self] size in self?.viewSize = size }
        view.contentMode = .scaleAspectFill
        view.clipsToBounds = true
        view.backgroundColor = .black
        view.isUserInteractionEnabled = true
        view.image = current.flatMap(Self.uiImage)
        preview = view
        return view
    }

    private static func uiImage(_ frame: CameraFrame) -> UIImage? {
        guard let image = frame.image, let cgImage = FrameImageCoding.cgImage(image) else { return nil }
        return UIImage(cgImage: cgImage, scale: 1, orientation: .right)  // the sensor's landscape, turned upright
    }
    #endif
}

#if os(iOS)
private final class FramePreviewView: UIImageView {
    private let onResize: (CGSize) -> Void
    init(onResize: @escaping (CGSize) -> Void) {
        self.onResize = onResize
        super.init(frame: .zero)
    }
    required init?(coder: NSCoder) { fatalError("not used from a storyboard") }
    override func layoutSubviews() {
        super.layoutSubviews()
        onResize(bounds.size)
    }
}
#endif
