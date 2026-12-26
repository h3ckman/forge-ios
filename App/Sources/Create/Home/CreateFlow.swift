// SPDX-License-Identifier: AGPL-3.0-only
import CaptureKit
import ForgeAI
import Foundation
import ModelViewer
import Observation
import ProjectFormat
import PrinterKit
import ProjectStore
import Sampo3DGeometry

/// Create's tab as a model (forge D-45): the one draft the home, the typing page and the camera
/// share, the stack's pages, what's presented over them, and the actions that save, make and
/// open. The actions are `CreateView`'s, unchanged in what they do; the views take what they
/// show from here, so the draft survives moving between pages and the camera.
@MainActor @Observable
final class CreateFlow {
    /// The draft in progress. Saving or making it starts a fresh one.
    private(set) var session: CaptureSession
    /// Create's stack above the home.
    var path: [CreateRoute] = []
    /// The camera cover, while it's up. However it closes (its X, Type, a cover over it), a scan
    /// with nothing scanned yet is a part again, since sizes alone never make a scan.
    var camera: CreateCameraRequest? {
        didSet { if camera == nil, session.goal == .scan, !session.hasScanned { session.goal = .part } }
    }
    /// The scan's Build Model cover, while it's up.
    var scanToBuild: ScanModelSession?
    /// A generator's editor cover, while it's up.
    var generator: GeneratorEditorModel?
    private(set) var isSaving = false { didSet { session.isBeingSaved = isBusy } }
    private(set) var isMaking = false { didSet { session.isBeingSaved = isBusy } }
    /// What went wrong, for the alert.
    var problem: SaveProblem?
    /// The project a draft was just saved as, for the alert.
    var savedProject: String?
    /// The offer to download Thingforge's model, at the first AI use.
    var localModelPrompt: LocalModelOffer?
    /// Describe It's sheet.
    var showsDescribeIt = false
    /// Suggest Values' sheet.
    var showsSuggestion = false
    let assistant = TemplateAssistant()
    /// A plate asked for while a cover was up: it opens once the cover has gone, since one
    /// cover can't present while another is on screen.
    private(set) var pendingPlate: WorkspaceSession?
    @ObservationIgnored private var cameraOpenedOnArrival = false
    /// What failed last, which Save as New Project does again.
    @ObservationIgnored private var failed = Failed.save
    private enum Failed { case save, makeIt }

    init(session: CaptureSession = CaptureSession()) {
        self.session = session
    }

    // MARK: Pages and covers

    /// Opens the camera on `goal`, zooming out of `zoomSource` when there is one.
    func openCamera(_ goal: CaptureGoal, zoomSource: String?) {
        session.goal = goal
        camera = CreateCameraRequest(goal: goal, zoomSource: zoomSource)
    }

    /// Measure a Part or Scan an Object, on the home.
    func startWithCamera(_ goal: CaptureGoal, zoomSource: String?) {
        makeWayForNewDraft()
        openCamera(goal, zoomSource: zoomSource)
    }

    /// Describe It, on the home.
    func startDescribing() {
        makeWayForNewDraft()
        showsDescribeIt = true
    }

    /// A start on the home is a new draft's when the one here is saved in Library as it is; any
    /// other goes on.
    private func makeWayForNewDraft() {
        guard session.saved != nil, !session.hasUnsavedChanges, !isBusy else { return }
        let old = session
        startFresh()
        old.discardStaging()
    }

    /// Open Create on the Camera: the camera opens by itself, once per launch.
    func openCameraOnArrival(settingIsOn: Bool) {
        guard settingIsOn, !cameraOpenedOnArrival else { return }
        cameraOpenedOnArrival = true
        camera = CreateCameraRequest(goal: .part, zoomSource: nil)
    }

    /// The typing page, from the camera's Type, Continue or Make It: the camera closes and the
    /// page is pushed, once.
    func showTyping() {
        camera = nil
        if path.last != .typing { path = [.typing] }
    }

    /// Make a Part, on the home: the typing page on the draft, whatever the camera last did.
    func makeAPart() {
        makeWayForNewDraft()
        session.goal = .part
        showTyping()
    }

    /// Describe It's words become the draft's, a part, and the typing page shows them.
    func describe(_ text: String) {
        session.goal = .part
        session.description = text
        showTyping()
    }

    /// Opens a plate now, or once the cover that's up has gone.
    func openPlate(_ plate: WorkspaceSession, with openWorkspace: OpenWorkspaceAction) {
        if camera != nil || scanToBuild != nil || generator != nil {
            pendingPlate = plate
            camera = nil
            scanToBuild = nil
            generator = nil
        } else {
            openWorkspace.open(plate)
        }
    }

    /// A cover has gone: the plate it asked for opens.
    func coverDismissed(with openWorkspace: OpenWorkspaceAction) {
        guard let plate = pendingPlate else { return }
        pendingPlate = nil
        openWorkspace.open(plate)
    }

    // MARK: Generators

    /// Opens the editor of the generator with this manifest id, on the chosen printer (forge
    /// D-61). `session` is the draft it may fill from; today's generators start from their
    /// defaults.
    func openGenerator(_ id: String, session: CaptureSession?) {
        guard let manifest = Generators.manifest(id) else {
            problem = SaveProblem(message: String(localized: "This version of Thingforge has no generator “\(id)”.", table: "Create",
                                                  comment: "Create: a generator asked for by an id the app doesn't have"))
            return
        }
        camera = nil
        generator = GeneratorEditorModel(manifest: manifest, context: Self.generatorContext(for: PrinterLibrary.shared.selected))
    }

    /// What the core knows of the printer: its build volume, so a part too big for it warns.
    static func generatorContext(for printer: PrinterRecord?) -> GeneratorContext {
        let bed = printer?.machine.buildVolume.map { GeneratorContext.Bed(width: $0.x, depth: $0.y, height: $0.z) }
        return GeneratorContext(printer: GeneratorContext.Printer(bed: bed))
    }

    /// Make, in the generator's editor: what it built is saved as a new project, and goes on a
    /// new plate once the cover has gone. The draft in Create stays as it is.
    func makeGenerated(_ result: GeneratorResult, by editor: GeneratorEditorModel, to location: ProjectLocation,
                       openWorkspace: OpenWorkspaceAction) async throws {
        let saved = try await GeneratorMaker.save(result, manifest: editor.manifest, name: editor.outputTitle, to: location)
        let afterCover = OpenWorkspaceAction { [self] plate in openPlate(plate, with: openWorkspace) }
        afterCover.with(result.plateObjects(named: editor.outputTitle, manifest: editor.manifest), title: saved.project.lastPathComponent,
                        destination: SliceDestination(location: saved.location, modelFile: saved.model))
    }

    // MARK: AI

    /// AI on, a model ready, and something to go on.
    func canSuggest(ai: AIServices?) -> Bool {
        session.aiAssistance >= .help && (ai?.provider != nil || ai?.localModelOffer != nil) && ai?.fillTemplate != nil
            && !session.description.isEmpty
    }

    /// Suggest Values. The first AI use without Thingforge's model offers it, unless Apple's
    /// model can answer and the offer was already turned down.
    func suggestTemplate(ai: AIServices?) {
        if let offer = ai?.localModelOffer, !(ai?.provider != nil && ai?.declinedLocalModel == true) {
            localModelPrompt = offer
            return
        }
        suggestWithCurrentModel(ai: ai)
    }

    func suggestWithCurrentModel(ai: AIServices?) {
        guard let provider = ai?.provider, let feature = ai?.fillTemplate else { return }
        assistant.suggest(for: session, provider: provider, feature: feature)
        showsSuggestion = true
    }

    /// The suggestion's values join the draft, each waiting for Keep or Clear.
    func apply(_ filled: FilledTemplate, from provider: AIProviderLabel) {
        session.markForReview(session.apply(filled, from: provider))
    }

    // MARK: Save Draft, Make It

    /// Whether Make It has something to build from: a part, or a scan with its photos. While
    /// photos are arriving it says so.
    var canBuild: Bool { session.goal == .part || session.scanSource != nil || session.photosAreArriving }

    /// Save Draft: the draft becomes a new project in Library, without a model, or goes back
    /// into the project it was continued from, and a fresh one starts.
    func save(to location: ProjectLocation) async {
        session.commitSizeBeingTyped()
        guard !session.isEmpty, !isBusy else { return }
        isSaving = true
        defer { isSaving = false }
        do {
            let project = try await session.save(to: location)
            savedProject = project.lastPathComponent
            startFresh()
        } catch {
            failed = .save
            problem = SaveProblem(error)
        }
    }

    /// Save as New Project, in the alert after Save Draft or Make It.
    func saveAsNewProject(to location: ProjectLocation, openWorkspace: OpenWorkspaceAction) async {
        session.startNewProject()
        switch failed {
        case .save: await save(to: location)
        case .makeIt: await makeIt(to: location, openWorkspace: openWorkspace)
        }
    }

    /// Make It: Scan's model from its photos, or the part built from its shape and sizes,
    /// saved and opened on the plate. A part that isn't ready yet shows the typing page, which
    /// says what it still needs.
    func makeIt(to location: ProjectLocation, openWorkspace: OpenWorkspaceAction) async {
        session.commitSizeBeingTyped()
        guard session.goal == .part else {
            if session.photosAreArriving {
                problem = SaveProblem(DraftProblem.Failure.photosArriving)
            } else {
                makeModel()
            }
            return
        }
        let plan = session.partPlan
        guard plan.isReady else {
            showTyping()
            return
        }
        guard !isBusy else { return }
        isMaking = true
        defer { isMaking = false }
        do {
            let made = try await GeneratorMaker.make(plan, from: session, to: location,
                                                     context: Self.generatorContext(for: PrinterLibrary.shared.selected))
            open(made.saved, objects: made.objects, with: openWorkspace)
        } catch {
            failed = .makeIt
            problem = SaveProblem(error)
        }
    }

    /// Build Model on what the scan has: Object Capture's images or enough photos. It starts
    /// at the review, or builds at once when `build`.
    func makeModel(build: Bool = false) {
        guard let source = session.scanSource else { return }
        let scan = ScanModelSession(capture: session, source: source)
        if build, Reconstruction.isSupported { scan.reconstruct() }
        scanToBuild = scan
    }

    /// The scan was saved as a project with its model: a fresh draft starts and the model goes
    /// on the plate once Build Model has closed.
    func useScannedModel(_ saved: ScanModelSession.Saved, with openWorkspace: OpenWorkspaceAction) {
        savedProject = saved.project.lastPathComponent
        open(saved, with: openWorkspace)
    }

    /// A made model is saved: a fresh draft starts and the model opens on the plate, which
    /// slices into its project. `objects` are its parts when making gave them; else the
    /// model file is read.
    func open(_ saved: ScanModelSession.Saved, objects: [ImportedObject]? = nil, with openWorkspace: OpenWorkspaceAction) {
        startFresh()
        do {
            let objects = try objects ?? MeshImport.read(contentsOf: saved.model)
            let afterCovers = OpenWorkspaceAction { [self] plate in openPlate(plate, with: openWorkspace) }
            afterCovers.with(objects, title: saved.project.lastPathComponent,
                             destination: SliceDestination(location: saved.location, modelFile: saved.model))
        } catch {
            problem = SaveProblem(message: error.localizedDescription)
        }
    }

    // MARK: A draft from Library

    /// The draft is being saved or made: it can't be put away yet.
    var isBusy: Bool { isSaving || isMaking }

    /// Opens `draft`, read from Library, on the typing page, in place of the one here.
    func open(draft: CaptureSession) {
        let old = session
        session = draft
        old.discardStaging()
        returnToDraft()
    }

    /// Goes back to the draft here, on the typing page.
    func returnToDraft() {
        // Open Create on the Camera would cover it on the first visit.
        cameraOpenedOnArrival = true
        path = [.typing]
    }

    /// Saves the draft here, so another can open in its place. Unlike Save Draft it says nothing.
    func putDraftAway(to location: ProjectLocation) async throws {
        guard !isBusy else { throw DraftProblem.Failure.busy }
        isSaving = true
        defer { isSaving = false }
        _ = try await session.save(to: location)
        startFresh()
    }

    /// The tier carries over: the next draft follows Settings › AI as this one did.
    private func startFresh() {
        session = CaptureSession(tier: session.tier)
    }

    // MARK: Plates

    /// New Plate: an empty plate.
    func newPlate(with openWorkspace: OpenWorkspaceAction, zoomSource: AnyHashable? = nil) {
        openWorkspace.empty(title: Self.newPlateTitle, zoomSource: zoomSource)
    }

    /// Import a Model: an empty plate that opens Files at once.
    func importModel(with openWorkspace: OpenWorkspaceAction, zoomSource: AnyHashable? = nil) {
        openWorkspace.empty(title: Self.newPlateTitle, importing: true, zoomSource: zoomSource)
    }

    /// Test Cube: a plate with the calibration cube on it.
    func testCube(with openWorkspace: OpenWorkspaceAction, zoomSource: AnyHashable? = nil) {
        openWorkspace.empty(title: Self.newPlateTitle, testCube: true, zoomSource: zoomSource)
    }

    /// Today's title for a new plate, in the app's own table so it stays as it was.
    static var newPlateTitle: String { String(localized: "New plate") }
}
