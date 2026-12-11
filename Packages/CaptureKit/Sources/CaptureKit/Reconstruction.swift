// SPDX-License-Identifier: MPL-2.0
import Foundation
import Observation
import RealityKit

/// Turns a folder of capture images into a model on this device with Apple's
/// `PhotogrammetrySession` (forge `docs/scanning.md`, D-08). iPhone and iPad reconstruct at
/// `.reduced` only (the SDK offers no other level there); more detail is the Mac helper's job
/// (D-19, `ReconstructionRequest`). Reports progress and its stage, and can be cancelled.
@MainActor @Observable
public final class Reconstruction {
    public enum Stage: Sendable, Equatable {
        case preparing, aligning, pointCloud, mesh, texture, optimizing
    }

    public enum State: Sendable, Equatable {
        case idle
        case running(fraction: Double, stage: Stage?, remaining: TimeInterval?)
        case finished(URL)
        case failed(String)
        case cancelled
    }

    public enum Failure: Error, LocalizedError {
        case unsupported

        public var errorDescription: String? {
            "This device can’t build models from photos. Ask your Mac to do it instead."
        }
    }

    public private(set) var state: State = .idle
    /// Images the session couldn't use, for a note after it finishes.
    public private(set) var skippedImages = 0

    @ObservationIgnored private var session: PhotogrammetrySession?
    @ObservationIgnored private var task: Task<Void, Never>?

    public init() {}

    /// Whether this device can reconstruct at all (a recent iPhone or iPad Pro; never the
    /// Simulator).
    public static var isSupported: Bool {
        #if targetEnvironment(simulator)
        false
        #else
        PhotogrammetrySession.isSupported
        #endif
    }

    /// Starts reconstructing `images` into a USDZ at `output`, reusing Object Capture's
    /// `checkpoint` when there is one.
    public func start(images: URL, checkpoint: URL?, output: URL) throws {
        guard Self.isSupported else { throw Failure.unsupported }
        cancel()
        var configuration = PhotogrammetrySession.Configuration()
        if let checkpoint { configuration.checkpointDirectory = checkpoint }
        configuration.isObjectMaskingEnabled = true
        let session = try PhotogrammetrySession(input: images, configuration: configuration)
        self.session = session
        skippedImages = 0
        state = .running(fraction: 0, stage: .preparing, remaining: nil)
        try FileManager.default.createDirectory(at: output.deletingLastPathComponent(), withIntermediateDirectories: true)
        try session.process(requests: [.modelFile(url: output, detail: .reduced)])
        task = Task { [weak self] in
            do {
                for try await event in session.outputs {
                    guard let self else { return }
                    self.handle(event, output: output)
                }
            } catch {
                self?.state = .failed(error.localizedDescription)
            }
        }
    }

    public func cancel() {
        session?.cancel()
        task?.cancel()
        task = nil
        session = nil
        if case .running = state { state = .cancelled }
    }

    /// A quick pass before the real one: where each camera stood, in image order (Y up when
    /// the images carry gravity, as Object Capture's and most phone photos do). Feeds
    /// `PhotoCoverage`. Much faster than building a model; still seconds to a minute.
    public static func cameraPositions(images: URL) async throws -> [SIMD3<Double>] {
        guard isSupported else { throw Failure.unsupported }
        let session = try PhotogrammetrySession(input: images, configuration: PhotogrammetrySession.Configuration())
        try session.process(requests: [.poses])
        for try await event in session.outputs {
            switch event {
            case .requestComplete(_, .poses(let poses)):
                return poses.posesBySample.keys.sorted().map { id in
                    let t = poses.posesBySample[id]!.translation
                    return SIMD3(Double(t.x), Double(t.y), Double(t.z))
                }
            case .requestError(_, let error):
                throw error
            case .processingCancelled:
                throw CancellationError()
            default:
                continue
            }
        }
        return []
    }

    private func handle(_ event: PhotogrammetrySession.Output, output: URL) {
        switch event {
        case .requestProgress(_, let fraction):
            if case .running(_, let stage, let remaining) = state {
                state = .running(fraction: fraction, stage: stage, remaining: remaining)
            }
        case .requestProgressInfo(_, let info):
            if case .running(let fraction, _, _) = state {
                state = .running(fraction: fraction, stage: info.processingStage.map(Self.stage), remaining: info.estimatedRemainingTime)
            }
        case .requestComplete(_, .modelFile(let url)):
            state = .finished(url)
        case .requestError(_, let error):
            state = .failed(error.localizedDescription)
        case .processingCancelled:
            state = .cancelled
        case .invalidSample, .skippedSample:
            skippedImages += 1
        case .processingComplete:
            if case .running = state { state = .finished(output) }
            session = nil
        default:
            break
        }
    }

    private static func stage(_ s: PhotogrammetrySession.Output.ProcessingStage) -> Stage {
        switch s {
        case .preProcessing: .preparing
        case .imageAlignment: .aligning
        case .pointCloudGeneration: .pointCloud
        case .meshGeneration: .mesh
        case .textureMapping: .texture
        case .optimization: .optimizing
        @unknown default: .optimizing
        }
    }
}
