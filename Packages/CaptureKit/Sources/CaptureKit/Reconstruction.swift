// SPDX-License-Identifier: MPL-2.0
import Foundation
import Observation
import RealityKit
import os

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
        case failed(ReconstructionFailure)
        case cancelled
    }

    public private(set) var state: State = .idle
    /// Images the session couldn't use, for a note after it finishes.
    public private(set) var skippedImages = 0

    static let log = Logger(subsystem: "app.forge.CaptureKit", category: "Reconstruction")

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

    /// The longest image side this device reconstructs from, in pixels; nil where it can't
    /// reconstruct. Imported photos are scaled to fit (`PhotoPreparation`).
    public static var maximumImageDimension: Int? {
        isSupported ? PhotogrammetrySession.limits.maximumInputImageDimension : nil
    }

    /// The most images this device reconstructs from; nil where it can't reconstruct.
    public static var maximumImageCount: Int? {
        isSupported ? PhotogrammetrySession.limits.maximumNumberOfInputImages : nil
    }

    /// Starts reconstructing `images` into a USDZ at `output`, reusing Object Capture's
    /// `checkpoint` when there is one.
    public func start(images: URL, checkpoint: URL?, output: URL) throws {
        guard Self.isSupported else { throw ReconstructionFailure.unsupported }
        cancel()
        var configuration = PhotogrammetrySession.Configuration()
        if let checkpoint { configuration.checkpointDirectory = checkpoint }
        configuration.isObjectMaskingEnabled = true
        let session: PhotogrammetrySession
        do {
            session = try PhotogrammetrySession(input: images, configuration: configuration)
        } catch {
            throw Self.failure(error)
        }
        self.session = session
        skippedImages = 0
        state = .running(fraction: 0, stage: .preparing, remaining: nil)
        try FileManager.default.createDirectory(at: output.deletingLastPathComponent(), withIntermediateDirectories: true)
        do {
            try session.process(requests: [.modelFile(url: output, detail: .reduced)])
        } catch {
            state = .idle
            self.session = nil
            throw Self.failure(error)
        }
        task = Task { [weak self] in
            do {
                for try await event in session.outputs {
                    guard let self else { return }
                    self.handle(event, output: output)
                }
            } catch {
                self?.state = .failed(Self.failure(error))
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
        guard isSupported else { throw ReconstructionFailure.unsupported }
        do {
            return try await poses(images: images)
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw failure(error)
        }
    }

    private static func poses(images: URL) async throws -> [SIMD3<Double>] {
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
            case .invalidSample(let id, let reason):
                log.notice("Poses: sample \(id) unusable: \(reason, privacy: .public)")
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
            state = .failed(Self.failure(error))
        case .processingCancelled:
            state = .cancelled
        case .invalidSample(let id, let reason):
            skippedImages += 1
            Self.log.notice("Sample \(id) unusable: \(reason, privacy: .public)")
        case .skippedSample:
            skippedImages += 1
        case .processingComplete:
            if case .running = state { state = .finished(output) }
            session = nil
        default:
            break
        }
    }

    /// Classifies a session error and logs the raw one, which the app never shows.
    static func failure(_ error: any Error) -> ReconstructionFailure {
        let ns = error as NSError
        log.error("PhotogrammetrySession failed: \(ns.domain, privacy: .public) \(ns.code) \(String(describing: error), privacy: .public)")
        if let error = error as? PhotogrammetrySession.Error {
            switch error {
            case .invalidImages: return .unreadableImages
            case .invalidOutput: return .couldNotWrite
            case .insufficientStorage(let bytes): return .outOfSpace(requiredBytes: bytes)
            @unknown default: return .other
            }
        }
        return ReconstructionFailure(error)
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
