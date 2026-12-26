// SPDX-License-Identifier: AGPL-3.0-only
import CaptureKit
import Foundation
import Observation
import ProjectFormat
import ProjectStore

/// One Create session (forge D-45): the description, photos, an Object Capture image set,
/// and the dimensions with every reading's source. Files are staged in a temporary folder laid
/// out like the project they'll become, then copied into the projects folder in one write
/// (D-12). Everything stays on the device (D-24).
@MainActor @Observable
final class CaptureSession {
    private(set) var record: CaptureRecord
    /// A LiDAR measurement waiting to be named.
    var pendingMeasurement: PendingMeasurement?

    struct PendingMeasurement: Identifiable, Equatable {
        let id = UUID()
        var valueMM: Double
        var toleranceMM: Double
    }

    @ObservationIgnored let staging: URL

    /// What the capture is for (forge D-45 update): a part made to fit unless the person
    /// picks Scan.
    var goal: CaptureGoal = .part
    /// The AI this device can use; caps the AI level. Follows Settings › AI.
    var tier: AITier
    /// The person's choice for this capture; `nil` until they make one.
    private var assistanceChoice: AIAssistance?

    /// How much AI this capture uses, whatever the goal: the person's choice, else Help,
    /// never more than the tier allows.
    var aiAssistance: AIAssistance {
        get { tier.clamp(assistanceChoice ?? Self.defaultAssistance) }
        set { assistanceChoice = tier.clamp(newValue) }
    }

    /// AI suggests and the person confirms, where the device has AI at all.
    static let defaultAssistance = AIAssistance.help

    /// AI's values from the last *Suggest values*, each waiting for keep or clear.
    private(set) var aiValuesToReview: Set<UUID> = []

    init(record: CaptureRecord = CaptureRecord(), staging: URL? = nil, tier: AITier = .available) {
        self.record = record
        self.tier = tier
        if let goal = record.goal { self.goal = goal }
        assistanceChoice = record.aiAssistance
        self.staging = staging ?? FileManager.default.temporaryDirectory
            .appendingPathComponent("Captures", isDirectory: true)
            .appendingPathComponent(record.id.uuidString, isDirectory: true)
    }

    /// The saved draft this one continues; `nil` for a new one.
    let saved: SavedCapture? = nil

    /// A draft saved in Library, opened to go on with: its files are in `staging` already.
    convenience init(continuing saved: SavedCapture, staging: URL, tier: AITier = .available) {
        self.init(tier: tier)
    }

    /// Something here would be lost if the draft went.
    var hasUnsavedChanges: Bool { false }

    var description: String {
        get { record.description }
        set { record.description = newValue }
    }

    var isEmpty: Bool { record.isEmpty }

    /// Prompts for dimensions not answered yet. A dimension with only readings too uncertain
    /// to use is still wanted.
    var prompts: [DimensionPrompt] {
        let answered = record.dimensions.filter { $0.readings.contains { !ReadingText.isTooUncertain($0) } }
        return DimensionPrompt.suggested(for: record.description, shape: partShape ?? PartShape.matching(record.description),
                                         answered: Set(answered.compactMap(\.prompt)))
    }

    /// The part *Make It* builds, when the person chose one; otherwise the description's words
    /// pick it (`PartShape.matching`).
    var partShape: PartShape?

    /// What *Make It* would do now.
    var partPlan: PartPlan { PartPlan(for: self) }

    /// The prompts still wanted that have no row of their own yet. A dimension whose only
    /// reading is too uncertain is still wanted, but it already shows, with its warning, as a
    /// dimension: listing its prompt too showed it twice (forge-ios#227).
    var promptsWithoutRows: [DimensionPrompt] {
        prompts.filter { prompt in
            !record.dimensions.contains { $0.prompt == prompt.id || $0.label.caseInsensitiveCompare(prompt.label) == .orderedSame }
        }
    }

    /// The capture's folder inside the project, e.g. `captures/2026-12-10T1532`.
    var captureFolder: String { ProjectLayout.captureFolder(for: record.created) }
    var stagedCaptureFolder: URL { staging.appendingPathComponent(captureFolder, isDirectory: true) }

    // MARK: Dimensions

    /// Adds a reading to the dimension it answers: the one with the same prompt, or the same
    /// label (ignoring case), or a new one.
    func add(_ reading: DimensionReading, label: String, prompt: DimensionPrompt? = nil) {
        let label = label.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = label.isEmpty ? (prompt?.label ?? String(localized: "Measurement")) : label
        if let index = record.dimensions.firstIndex(where: { dimension in
            (prompt != nil && dimension.prompt == prompt?.id) || dimension.label.caseInsensitiveCompare(name) == .orderedSame
        }) {
            record.dimensions[index].readings.append(reading)
        } else {
            record.dimensions.append(PartDimension(label: name, prompt: prompt?.id, readings: [reading]))
        }
    }

    func addTyped(_ valueMM: Double, label: String, prompt: DimensionPrompt? = nil) {
        add(DimensionReading(valueMM: valueMM, source: .typed), label: label, prompt: prompt)
    }

    /// Names the pending LiDAR measurement and files it.
    func commitPending(label: String, prompt: DimensionPrompt? = nil) {
        guard let pending = pendingMeasurement else { return }
        let reading = DimensionReading(valueMM: pending.valueMM, source: .lidar, toleranceMM: pending.toleranceMM)
        add(reading, label: label, prompt: prompt)
        lastMeasurement = reading.id
        pendingMeasurement = nil
    }

    /// The camera measurement added last, which *Undo* takes back while measuring.
    private(set) var lastMeasurement: UUID?

    /// Takes back the last camera measurement.
    func undoLastMeasurement() {
        guard let reading = lastMeasurement,
              let dimension = record.dimensions.first(where: { $0.readings.contains { $0.id == reading } }) else { return }
        removeReading(reading, from: dimension.id)
        lastMeasurement = nil
    }

    /// Measuring has ended: Undo starts from nothing next time.
    func forgetLastMeasurement() {
        lastMeasurement = nil
    }

    func removeDimensions(at offsets: IndexSet) {
        record.dimensions.remove(atOffsets: offsets)
    }

    func removeReading(_ readingID: UUID, from dimensionID: UUID) {
        guard let index = record.dimensions.firstIndex(where: { $0.id == dimensionID }) else { return }
        record.dimensions[index].readings.removeAll { $0.id == readingID }
        if record.dimensions[index].readings.isEmpty { record.dimensions.remove(at: index) }
    }

    /// The reading of `dimensionID` waiting for review, if any.
    func readingToReview(in dimensionID: UUID) -> DimensionReading? {
        record.dimensions.first { $0.id == dimensionID }?.readings.first { aiValuesToReview.contains($0.id) }
    }

    func markForReview(_ readingIDs: [UUID]) {
        aiValuesToReview.formUnion(readingIDs)
    }

    /// Keeps AI's value: it stays, marked AI as before, and stops asking.
    func keepAIValue(_ readingID: UUID) {
        aiValuesToReview.remove(readingID)
    }

    /// Clears AI's value from its dimension.
    func clearAIValue(_ readingID: UUID, from dimensionID: UUID) {
        aiValuesToReview.remove(readingID)
        removeReading(readingID, from: dimensionID)
    }

    // MARK: Photos and Object Capture

    /// Stores a photo in the staged capture folder: one taken here, or one imported from
    /// Photos or Files (kept in its own format, `fileExtension`). All go into `photos/`, so
    /// taken and imported photos are one capture.
    func addPhoto(_ data: Data, taken: Date = .now, fileExtension: String = "heic") throws {
        let ext = fileExtension.isEmpty ? "heic" : fileExtension.lowercased()
        let file = ProjectLayout.photoFile(index: record.photos.count + 1, fileExtension: ext)
        let url = stagedCaptureFolder.appendingPathComponent(file)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url)
        record.photos.append(CapturePhoto(file: file, taken: taken))
    }

    /// Stores a photo taken here with its depth: Part's (ARKit) as a PNG and an intrinsics
    /// file in `depth/` (out of `photos/`, which reconstruction reads whole); Scan's (the LiDAR camera) is inside the HEIC already, and is
    /// recorded only when the file really carries it (`spec/capture.schema.json` › `depth`).
    func addPhoto(_ photo: EnginePhoto, taken: Date = .now) throws {
        let file = ProjectLayout.photoFile(index: record.photos.count + 1)
        var depth: CapturePhotoDepth?
        if let kept = photo.depth {
            let files = try kept.write(forPhoto: file, in: stagedCaptureFolder)
            depth = CapturePhotoDepth(file: files.map, intrinsics: files.intrinsics)
        } else if PhotoDepth.embeddedDepthSize(in: photo.data) != nil {
            depth = .embedded
        }
        try addPhoto(photo.data, taken: taken)
        if let depth { record.photos[record.photos.count - 1].depth = depth }
    }

    /// Photos picked but not stored yet. The count shown is the stored photos plus a note of
    /// these, and nothing builds a model while any are still arriving.
    private(set) var photosBeingAdded = 0
    /// Photos the shutter was pressed for and the camera hasn't handed over yet.
    var photosBeingTaken = 0
    /// Something was scanned, or is on its way: photos, or Object Capture's images.
    var hasScanned: Bool {
        !record.photos.isEmpty || record.objectCaptureImages != nil || photosBeingAdded > 0 || photosBeingTaken > 0
    }
    /// Photos added from Photos or Files in this session (not taken here).
    private(set) var importedPhotos = 0

    /// Imports `count` photos from Photos or Files, in order. `load(i)` fetches the i-th
    /// photo's bytes (nil when it has none). Each is readied for reconstruction off the main
    /// actor (`PhotoPreparation`: a format and size this device's `PhotogrammetrySession`
    /// reads) and stored as it arrives. Returns the photos that couldn't be added.
    @discardableResult
    func importPhotos(count: Int, maxDimension: Int? = Reconstruction.maximumImageDimension,
                      load: @escaping @Sendable (Int) async throws -> Data?) async -> [PhotoImportFailure] {
        guard count > 0 else { return [] }
        photosBeingAdded += count
        var failures: [PhotoImportFailure] = []
        for index in 0..<count {
            defer { photosBeingAdded -= 1 }
            do {
                guard let data = try await load(index) else {
                    failures.append(.notAnImage)
                    continue
                }
                let prepared = try await Task.detached(priority: .userInitiated) {
                    try PhotoPreparation.prepare(data, maxDimension: maxDimension)
                }.value
                try addPhoto(prepared.data, fileExtension: prepared.fileExtension)
                importedPhotos += 1
            } catch is PhotoPreparation.Failure {
                failures.append(.notAnImage)
            } catch {
                failures.append(.couldNotStore)
            }
        }
        coveragePrompt = nil
        return failures
    }

    enum PhotoImportFailure: Equatable {
        case notAnImage, couldNotStore
    }

    /// URLs of the staged photos, for thumbnails.
    var photoURLs: [URL] { record.photos.map { stagedCaptureFolder.appendingPathComponent($0.file) } }

    /// Where a guided Object Capture writes its images and checkpoint (created, empty).
    func prepareObjectCapture() throws -> (images: URL, checkpoint: URL) {
        let images = stagedCaptureFolder.appendingPathComponent(ProjectLayout.objectCaptureImagesFolder, isDirectory: true)
        let checkpoint = stagedCaptureFolder.appendingPathComponent(ProjectLayout.objectCaptureCheckpointFolder, isDirectory: true)
        let fm = FileManager.default
        for folder in [images, checkpoint] {
            try? fm.removeItem(at: folder)  // a cancelled earlier run in this session
            try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        return (images, checkpoint)
    }

    func objectCaptureFinished(_ walkAround: ScanReview.WalkAround = ScanReview.WalkAround()) {
        record.objectCaptureImages = ProjectLayout.objectCaptureImagesFolder
        self.walkAround = walkAround
    }

    /// What the last walk-around did (passes, the bottom), for the review.
    private(set) var walkAround: ScanReview.WalkAround?

    /// Records the model reconstructed into the staged capture folder.
    func reconstructionFinished(file: String, detail: ReconstructionDetail, on: String = "device") {
        record.model = CaptureModel(file: file, detail: detail, reconstructedOn: on)
    }

    /// Photos taken by hand are enough to try building a model from (Apple suggests 20 or more
    /// views; fewer rarely reconstruct).
    static let minimumPhotosForModel = PhotoRecommendation.minimum

    /// What a model could be built from: Object Capture's images (with any photos merged in),
    /// else enough photos.
    var scanSource: ScanModelSession.Source? {
        guard photosBeingAdded == 0 else { return nil }
        if record.objectCaptureImages != nil { return record.photos.isEmpty ? .objectCapture : .mixed }
        if record.photos.count >= Self.minimumPhotosForModel { return .photos }
        return nil
    }

    /// A thin side the coverage check found, shown on the Scan card until more photos come.
    /// A suggestion; nothing waits on it.
    var coveragePrompt: PhotoCoverage.Gap?

    /// Counts a new photo against the prompt; it goes once its photos are taken.
    func photoTakenForPrompt() {
        guard var prompt = coveragePrompt else { return }
        prompt.missing -= 1
        coveragePrompt = prompt.missing > 0 ? prompt : nil
    }

    // MARK: Saving

    /// Writes `capture.json` and `forge.json` into the staging folder, then copies it into
    /// `location` as a new project named from the description. Returns the project's folder.
    func save(to location: ProjectLocation) async throws -> URL {
        let name = ProjectLayout.projectFolderName(from: record.description)
            ?? (goal == .scan ? String(localized: "Scan \(record.created.formatted(date: .abbreviated, time: .shortened))")
                              : String(localized: "Part \(record.created.formatted(date: .abbreviated, time: .shortened))"))
                .replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: ".")
        let fm = FileManager.default
        record.goal = goal
        record.aiAssistance = aiAssistance
        try fm.createDirectory(at: stagedCaptureFolder, withIntermediateDirectories: true)
        try JSONEncoder.forge.encode(record).write(to: stagedCaptureFolder.appendingPathComponent(CaptureRecord.fileName))
        let forgeFile = ForgeProjectFile(name: name, created: record.created, captures: [captureFolder])
        try JSONEncoder.forge.encode(forgeFile).write(to: staging.appendingPathComponent(ProjectLayout.forgeFileName))
        let project = try await ProjectWriter.createProject(named: name, from: staging, in: location)
        try? fm.removeItem(at: staging)
        return project
    }

    /// Throws away the staged files (after saving, or when the person starts over).
    func discardStaging() {
        try? FileManager.default.removeItem(at: staging)
    }
}
