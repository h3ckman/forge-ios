// SPDX-License-Identifier: AGPL-3.0-only
import CaptureKit
import Foundation
import MeshKit
import Observation
import ProjectFormat
import ProjectStore
import SwiftUI

/// From a capture's images to a printable model, with no AI (forge `docs/scanning.md`, D-08):
/// Apple's `PhotogrammetrySession` reconstructs on the device, MeshKit converts, repairs,
/// cuts a flat base and scales to a measured dimension, and every step lands in a recipe
/// beside the model. Works on the capture's staged folder, so the scan, the model and its
/// recipe reach the projects folder in the capture's one write (D-12). Nothing leaves the
/// device (D-24).
@MainActor @Observable
final class ScanModelSession: Identifiable {
    let id = UUID()
    enum Phase: Equatable {
        /// Waiting to start: on-device reconstruction is possible, or only the Mac can do it.
        case start(onDevice: Bool)
        case reconstructing(fraction: Double, stage: Reconstruction.Stage?, remaining: TimeInterval?)
        /// Reading the model and making it printable.
        case preparing
        case ready
        case failed(String)
    }

    /// Where the images came from: Object Capture, photos (taken in Create or imported from
    /// Photos or Files), or both merged into one capture.
    enum Source: String {
        case objectCapture, photos, mixed
    }

    let capture: CaptureSession
    let source: Source
    private(set) var phase: Phase
    /// Converted, repaired and within the triangle budget.
    private(set) var scan: PrintableScan?
    /// The finished mesh for the current choices.
    private(set) var result: Mesh?
    private(set) var resultHealth: MeshHealth?
    private(set) var unitsStated = true
    /// The prepared mesh seen from the front, drawn once for the side view.
    private(set) var profile: (path: Path, bounds: Bounds)?
    /// The Mac has been asked for more detail (`request.json` written).
    private(set) var macRequested = false
    /// Why the last build or coverage check failed, for the actions offered with it.
    private(set) var lastFailure: ReconstructionFailure?

    // Choices
    var flatBase = true { didSet { refresh() } }
    /// Height of the base cut above the bottom of the prepared mesh, mm.
    var cutHeight = 0.0 { didSet { refresh() } }
    private(set) var suggestedCutHeight = 0.0
    var sizeTarget: SizeTarget = .asScanned { didSet { refresh() } }
    var sizeAxis: MeshAxis = .x { didSet { refresh() } }

    enum SizeTarget: Hashable {
        case asScanned
        /// A capture dimension's best reading.
        case dimension(UUID)
        case typed(Double)
    }

    @ObservationIgnored private let reconstruction = Reconstruction()
    @ObservationIgnored private let activity: SliceActivity
    @ObservationIgnored private var observer: Task<Void, Never>?
    @ObservationIgnored private var refreshTask: Task<Void, Never>?

    init(capture: CaptureSession, source: Source, activity: SliceActivity = SliceActivity(kind: .scan)) {
        self.capture = capture
        self.source = source
        self.activity = activity
        phase = .start(onDevice: Reconstruction.isSupported)
    }

    /// A session already holding a prepared mesh: previews and tests, where nothing can
    /// reconstruct.
    init(capture: CaptureSession, prepared: PrintableScan) {
        self.capture = capture
        source = .objectCapture
        activity = SliceActivity(kind: .scan, isEnabled: false)
        phase = .start(onDevice: false)
        adopt(prepared)
    }

    // MARK: Folders

    var captureFolder: URL { capture.stagedCaptureFolder }
    var imagesFolderName: String {
        source == .photos ? ProjectLayout.photosFolder : ProjectLayout.objectCaptureImagesFolder
    }
    private var modelURL: URL { captureFolder.appendingPathComponent(ProjectLayout.reconstructedModelFile) }
    /// Object Capture's checkpoint, only when its images are the whole input (photos added
    /// later would make it stale).
    private var checkpointURL: URL? {
        guard source == .objectCapture else { return nil }
        let url = captureFolder.appendingPathComponent(ProjectLayout.objectCaptureCheckpointFolder, isDirectory: true)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    /// The folder `PhotogrammetrySession` reads. For a mixed capture, a temporary folder of
    /// hard links to both sets, so nothing is copied and the capture's own folders stay as
    /// they are.
    func inputFolder() throws -> URL {
        let fm = FileManager.default
        guard source == .mixed else { return captureFolder.appendingPathComponent(imagesFolderName, isDirectory: true) }
        let merged = capture.staging.appendingPathComponent(".scan-input", isDirectory: true)
        try? fm.removeItem(at: merged)
        try fm.createDirectory(at: merged, withIntermediateDirectories: true)
        for folder in [ProjectLayout.objectCaptureImagesFolder, ProjectLayout.photosFolder] {
            let dir = captureFolder.appendingPathComponent(folder, isDirectory: true)
            for file in (try? fm.contentsOfDirectory(atPath: dir.path)) ?? [] where !file.hasPrefix(".") {
                try fm.linkItem(at: dir.appendingPathComponent(file), to: merged.appendingPathComponent("\(folder)-\(file)"))
            }
        }
        return merged
    }

    /// Images this build reads: Object Capture's, the photos, or both.
    var imageCount: Int {
        let images = captureFolder.appendingPathComponent(ProjectLayout.objectCaptureImagesFolder)
        let objectCapture = ((try? FileManager.default.contentsOfDirectory(atPath: images.path)) ?? []).filter { !$0.hasPrefix(".") }.count
        switch source {
        case .objectCapture: return objectCapture
        case .photos: return capture.record.photos.count
        case .mixed: return objectCapture + capture.record.photos.count
        }
    }

    // MARK: Coverage

    /// Which sides the photos see, after a quick poses pass; `nil` until checked.
    private(set) var coverage: PhotoCoverage?
    /// Where the poses pass placed each camera, Y up, for the review's stage.
    private(set) var cameras: [SIMD3<Double>] = []
    /// The object's center in the cameras' frame, when known; their middle otherwise.
    private(set) var camerasCenter: SIMD3<Double>?
    private(set) var isCheckingCoverage = false
    private(set) var coverageNote: String?

    /// Estimates where each photo was taken from and finds the thin sides. A suggestion only:
    /// building works whatever it finds.
    func checkCoverage() async {
        isCheckingCoverage = true
        coverageNote = nil
        defer { isCheckingCoverage = false }
        do {
            let cameras = try await Reconstruction.cameraPositions(images: try inputFolder())
            if cameras.count < 3 {
                coverageNote = String(localized: "Too few photos matched each other to place the cameras. More photos with overlap help.")
            } else {
                coverage = PhotoCoverage(cameras: cameras)
                self.cameras = cameras
                let unplaced = imageCount - cameras.count
                if unplaced > 0 {
                    coverageNote = String(localized: "^[\(unplaced) photo](inflect: true) didn’t match the others (blurred, or too little overlap).")
                }
            }
        } catch is CancellationError {
            return
        } catch {
            let failure = ReconstructionFailure(error)
            lastFailure = failure
            coverageNote = Self.message(for: failure, source: source)
        }
    }

    /// Sets the cameras directly: previews and tests, where nothing can estimate poses.
    func setCameras(_ cameras: [SIMD3<Double>], center: SIMD3<Double>? = nil) {
        self.cameras = cameras
        camerasCenter = center
        coverage = PhotoCoverage(cameras: cameras, center: center)
    }

    /// The review opened: place the cameras once, where this device can.
    func reviewAppeared() async {
        guard coverage == nil, !isCheckingCoverage, coverageNote == nil, Reconstruction.isSupported else { return }
        await checkCoverage()
    }

    /// What the review shows: photos, or a walk-around that's over (its session is gone, so
    /// it can't take another pass here).
    var review: ScanReview {
        let kind: ScanReview.Capture = source == .photos
            ? .photos(count: imageCount)
            : .walkAround(capture.walkAround ?? ScanReview.WalkAround(photos: imageCount), live: false)
        return ScanReview(capture: kind, coverage: coverage, size: .lidar(in: capture.record.dimensions))
    }

    // MARK: Reconstruction

    func reconstruct() {
        lastFailure = nil
        do {
            try reconstruction.start(images: try inputFolder(), checkpoint: checkpointURL, output: modelURL)
        } catch {
            fail(ReconstructionFailure(error))
            return
        }
        phase = .reconstructing(fraction: 0, stage: .preparing, remaining: nil)
        activity.begin(title: String(localized: "Building your scan")) { [weak self] _ in
            self?.cancel()
        }
        observer = Task { [weak self] in
            while let self, !Task.isCancelled {
                switch reconstruction.state {
                case .running(let fraction, let stage, let remaining):
                    phase = .reconstructing(fraction: fraction, stage: stage, remaining: remaining)
                    activity.update(fraction: fraction, stage: Self.stageText(stage))
                case .finished(let url):
                    activity.end(success: true)
                    capture.reconstructionFinished(file: url.lastPathComponent, detail: .reduced)
                    await prepare(url)
                    return
                case .failed(let failure):
                    activity.end(success: false)
                    let unusable = failure == .processingFailed && reconstruction.skippedImages >= imageCount
                    fail(unusable ? .unreadableImages : failure)
                    return
                case .cancelled:
                    activity.end(success: false)
                    phase = .start(onDevice: Reconstruction.isSupported)
                    return
                case .idle:
                    break
                }
                await withCheckedContinuation { continuation in
                    withObservationTracking { _ = self.reconstruction.state } onChange: { continuation.resume() }
                }
            }
        }
    }

    func cancel() {
        reconstruction.cancel()
        observer?.cancel()
        activity.end(success: false)
        if case .reconstructing = phase { phase = .start(onDevice: Reconstruction.isSupported) }
    }

    private func fail(_ failure: ReconstructionFailure) {
        lastFailure = failure
        phase = .failed(Self.message(for: failure, source: source))
    }

    /// Plain words for a failed build or coverage check: what happened and what to do next.
    /// Never the framework's domain or code.
    static func message(for failure: ReconstructionFailure, source: Source) -> String {
        switch failure {
        case .unsupported:
            return String(localized: "This device can’t build models from photos. Ask your Mac to build it instead.")
        case .unreadableImages:
            return String(localized: "These photos couldn’t be read to build a model. Photos taken here in Thingforge, or a Walk around capture, work best.")
        case .processingFailed:
            return source == .objectCapture
                ? String(localized: "This scan couldn’t be turned into a model on this device. Try Walk around again with slower, closer passes, or ask your Mac to build it.")
                : String(localized: "The photos couldn’t be matched to each other, so there’s nothing to build from. This happens when they overlap too little, show different things, or the object is plain or shiny. Take photos all round one object, each overlapping the last; use Walk around for a guided capture; or ask your Mac, which matches photos better.")
        case .outOfSpace(let bytes):
            if let bytes, bytes > 0 {
                let size = bytes.formatted(.byteCount(style: .file))
                return String(localized: "There isn’t enough free space on this device to build the model. Free up about \(size) and try again.")
            }
            return String(localized: "There isn’t enough free space on this device to build the model. Free up some space and try again.")
        case .couldNotWrite:
            return String(localized: "Thingforge couldn’t write the model on this device. Try again; if it keeps happening, restart Thingforge.")
        case .other:
            return String(localized: "Building the model stopped unexpectedly. Try again, or ask your Mac to build it.")
        }
    }

    /// More photos than this device builds from; the rest would be left out.
    var exceedsDeviceImageLimit: Bool {
        guard let limit = Reconstruction.maximumImageCount else { return false }
        return imageCount > limit
    }

    static func stageText(_ stage: Reconstruction.Stage?) -> String {
        switch stage {
        case .preparing, nil: String(localized: "Getting the photos ready")
        case .aligning: String(localized: "Lining the photos up")
        case .pointCloud: String(localized: "Finding points")
        case .mesh: String(localized: "Building the surface")
        case .texture: String(localized: "Adding colour")
        case .optimizing: String(localized: "Finishing")
        }
    }

    /// Reads a reconstructed model and makes it printable, off the main actor.
    func prepare(_ url: URL) async {
        phase = .preparing
        do {
            let (scan, stated) = try await Task.detached(priority: .userInitiated) {
                let model = try ScanReading.read(url)
                return (PrintableScan(source: model.mesh, units: model.units), model.unitsStated)
            }.value
            unitsStated = stated
            adopt(scan)
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }

    private func adopt(_ scan: PrintableScan) {
        self.scan = scan
        profile = ScanProfile.silhouette(of: scan.prepared)
        let bottom = scan.prepared.bounds.min.z
        suggestedCutHeight = max(0, scan.suggestedCut.point.z - bottom)
        cutHeight = suggestedCutHeight
        phase = .ready
        refresh()
    }

    // MARK: Choices

    /// Readings the scan can be scaled to: every dimension with a value.
    var dimensions: [PartDimension] { capture.record.dimensions.filter { $0.best != nil } }

    /// The height a cut may go up to: half the object.
    var maximumCutHeight: Double { (scan?.prepared.bounds.size.z ?? 0) / 2 }

    var choices: PrintableScan.Choices {
        guard let scan else { return .init() }
        var c = PrintableScan.Choices()
        if flatBase {
            let z = scan.prepared.bounds.min.z + cutHeight
            c.cut = .horizontal(z: z)
            c.cutIsSuggested = abs(cutHeight - suggestedCutHeight) < 0.005
        }
        if let (target, reference) = scaleTarget(),
           let factor = scan.finished(.init(cut: c.cut)).scaleFactor(toMatch: target, along: sizeAxis) {
            c.scale = factor
            c.scaleReference = reference
        }
        return c
    }

    private func scaleTarget() -> (Double, ScaleReference)? {
        switch sizeTarget {
        case .asScanned: return nil
        case .typed(let mm): return (mm, ScaleReference(axis: sizeAxis, targetMM: mm, source: DimensionSource.typed.rawValue))
        case .dimension(let id):
            guard let d = capture.record.dimensions.first(where: { $0.id == id }), let best = d.best else { return nil }
            return (best.valueMM, ScaleReference(axis: sizeAxis, targetMM: best.valueMM, dimension: id, source: best.source.rawValue))
        }
    }

    /// Recomputes the finished mesh shortly after the choices stop changing (a slider drag).
    private func refresh() {
        guard let scan else { return }
        refreshTask?.cancel()
        let choices = self.choices
        refreshTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(120))
            guard !Task.isCancelled else { return }
            let mesh = await Task.detached(priority: .userInitiated) { scan.finished(choices) }.value
            guard !Task.isCancelled, let self else { return }
            result = mesh
            resultHealth = mesh.health
        }
    }

    /// Waits for the latest choices to be applied.
    func settled() async { await refreshTask?.value }

    // MARK: Mac

    /// Writes `request.json` so the Mac helper (D-19) reconstructs this capture at `.raw`
    /// once the project syncs.
    func askMacForDetail(_ detail: ReconstructionDetail = .raw) throws {
        let request = ReconstructionRequest(
            detail: detail, images: imagesFolderName,
            moreImages: source == .mixed ? [ProjectLayout.photosFolder] : nil,
            checkpoint: checkpointURL == nil ? nil : ProjectLayout.objectCaptureCheckpointFolder)
        try FileManager.default.createDirectory(at: captureFolder, withIntermediateDirectories: true)
        try JSONEncoder.forge.encode(request).write(to: captureFolder.appendingPathComponent(ProjectLayout.reconstructionRequestFile))
        macRequested = true
    }

    // MARK: Saving

    struct Saved {
        let project: URL
        let model: URL
        let location: ProjectLocation
    }

    /// Writes STL, 3MF and the recipe into a new `vN/` folder beside the capture, then saves
    /// the whole capture as a new project in one write.
    func save(to location: ProjectLocation, application: String = ScanModelSession.applicationName) async throws -> Saved {
        guard let scan else { throw ScanReading.ReadError.noTriangles }
        await settled()
        let choices = self.choices
        let mesh = result ?? scan.finished(choices)
        let title = capture.record.description.isEmpty ? String(localized: "Scan") : (ProjectLayout.projectFolderName(from: capture.record.description) ?? String(localized: "Scan"))
        let fm = FileManager.default
        let iteration = ProjectLayout.nextIterationFolder { fm.fileExists(atPath: capture.staging.appendingPathComponent($0).path) }
        let folder = capture.staging.appendingPathComponent(iteration, isDirectory: true)
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)

        let modelSource = capture.record.model?.file ?? ProjectLayout.reconstructedModelFile
        let provenance = Provenance(
            title: title, application: application,
            source: source == .photos
                ? String(localized: "Photo scan, reconstructed on this device (reduced detail)")
                : String(localized: "Object Capture scan, reconstructed on this device (reduced detail)"))
        let stl = "\(iteration)/\(title).stl", threeMF = "\(iteration)/\(title).3mf"
        let recipe = MeshRecipe(
            source: .init(file: "\(capture.captureFolder)/\(modelSource)", capture: source.rawValue,
                          detail: (capture.record.model?.detail ?? .reduced).rawValue,
                          reconstructedOn: capture.record.model?.reconstructedOn ?? "device"),
            operations: scan.operations(choices), outputs: [stl, threeMF], provenance: provenance)
        try await Task.detached(priority: .userInitiated) {
            try STLWriter.data(for: mesh, header: "Thingforge scan: \(title)").write(to: folder.appendingPathComponent("\(title).stl"))
            try ThreeMFWriter.data(for: mesh, provenance: provenance).write(to: folder.appendingPathComponent("\(title).3mf"))
            try JSONEncoder.forge.encode(recipe).write(to: folder.appendingPathComponent("\(title).\(MeshRecipe.fileExtension)"))
        }.value
        try? fm.removeItem(at: capture.staging.appendingPathComponent(".scan-input"))
        let project = try await capture.save(to: location)
        return Saved(project: project, model: project.appendingPathComponent(stl), location: location)
    }

    static var applicationName: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        return version.map { "Thingforge \($0)" } ?? "Thingforge"
    }
}
