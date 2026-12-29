// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import GCodeKit
import Observation
import PrinterKit
import UniformTypeIdentifiers
import ModelViewer

/// One Workspace: the plate editor, the mode, the slicer, its profiles and its result. One
/// per window (forge docs/ui-design.md, "State"): the layouts for every size class read this
/// same object, so resizing a window never loses the selection, the camera, or a slice.
@MainActor
@Observable
final class WorkspaceModel {
    enum Mode: String, CaseIterable, Identifiable {
        case prepare, preview
        var id: Self { self }
    }

    enum SliceState: Equatable {
        case idle
        case slicing(progress: Double, stage: String)
        case done(SliceResult)
        case failed(String, advice: String?)
    }

    enum ProfilesState: Equatable {
        case loading
        case loaded
        case failed(String)
    }

    /// A page pushed onto the inspector's navigation stack.
    enum InspectorPage: Hashable {
        case object(UUID)
        case machine, process, filament
        /// Print or Export the finished slice.
        case handOff
        /// The checks before a print, for the slice at `gcode`.
        case beforePrinting(PreflightRoute, gcode: URL)
    }

    enum PreviewState {
        case none
        case loading
        case loaded(GCodeDocument)
        case failed(String)
    }

    let title: String
    let editor: PlateEditor
    var mode: Mode = .prepare
    /// Every slicer the plate can use, the default one first.
    let slicers: [any PlateSlicing]
    /// The one that slices the plate.
    private(set) var slicer: any PlateSlicing
    /// The profiles of each slicer that could be read, by its id.
    private var libraries: [String: SlicerProfiles] = [:]
    /// The choices with the slicer before, while the plate asks which of the new one's printers to use.
    private var carry: SlicerCarry?
    /// The choices the plate had before another slicer took over, while the new ones aren't the
    /// person's yet: a switch is asking for a printer, or the plate's own slicer couldn't be read.
    /// It stays kept with them, and choosing their slicer brings them back.
    private var before: Choices?
    /// The slicers whose profiles couldn't be read; the plate names them.
    private(set) var unreadableSlicers: [UnreadableSlicer] = []
    /// The plate asks which printer it is, and the slicer that knows may be one that couldn't be read.
    var isMissingItsSlicer: Bool {
        guard openQuestion == .machine, !unreadableSlicers.isEmpty else { return false }
        if before?.isReopened == true { return true }
        return isForSavedPrinter && printer != nil && !profiles.knows(printer)
    }
    private var isSwitching = false
    /// Whether the plate slices for the saved printer, as of the last time its slicer changed, so
    /// that a choice among the slicer's printers says which one the saved printer is.
    private(set) var isForSavedPrinter = true
    /// The slicer a reopened plate was kept with; it stays, whoever else knows the printer.
    private var reopenedSlicer: String?
    /// What the last switch to another slicer couldn't keep; nil once the person chose again.
    var slicerChange: SlicerChange?
    /// The slicer's estimate is over what the app may use: the plate asks before it slices.
    var memoryWarning: MemoryWarning?
    /// The saved printer this plate is for, if any (PrinterKit, forge D-39). Says which of the
    /// engine's printers to slice for, and is where Print sends.
    private(set) var printer: PrinterRecord?
    /// Where the printer chosen for it is kept.
    private let printers: PrinterLibrary
    /// Where slices are saved: the iteration folder of the model this was opened from.
    let destination: SliceDestination?
    let checker: (any GCodeChecking)?

    private(set) var profiles: SlicerProfiles = .empty
    private(set) var profilesState: ProfilesState = .loading
    /// The printer, process and filament chosen so far. Choosing another printer keeps the process
    /// and the filament if it offers them, else takes its standard process and its own filament of
    /// the same material; what it can't tell stays nil, and the plate asks (`openQuestion`).
    var picks = ProfilePicks() {
        didSet {
            if let filament = picks.filament { material = profiles.material(of: filament) }
            if !isSwitching, picks != oldValue {
                slicerChange = nil
                before = nil
            }
            guard picks.printer != oldValue.printer else { return }
            if !isSwitching, let carry, let chosen = picks.printer { finish(carry, for: chosen) }
            picks = profiles.completed(picks, material: material)
            if let machine = printerProfile?.machine { editor.setMachine(machine) }
            keepPrinterChoice()
        }
    }
    /// The profiles to slice with; nil until the engine's profiles load and all three are chosen.
    var selection: ProfileSelection? { picks.selection }
    /// What the plate is printed in: Settings' default material, else the one loaded in the printer,
    /// else PLA; then whatever filament is picked is made of.
    private(set) var material: String?

    /// The person's changes to the process (layer height, infill, supports).
    var settings = CommonSettings()
    /// The selected process's own values for the same settings; nil until the engine says.
    private(set) var processValues: CommonSettings?

    private(set) var slice: SliceState = .idle
    /// The plate revision the current result was sliced from.
    private(set) var slicedRevision: Int?
    /// The profiles and settings the current result was sliced with.
    private var slicedWith: (slicer: String, ProfileSelection, CommonSettings)?
    /// The slice folder in the project, once saved there.
    private(set) var savedFolder: URL?
    private(set) var saveError: String?
    private(set) var check: GCodeCheck?
    private(set) var isChecking = false
    private(set) var preview: PreviewState = .none
    var importError: String?
    private(set) var isImporting = false
    /// The Files picker is open.
    var showingImporter = false
    /// The file AR Quick Look shows while it's open (`showAR()`).
    var arFile: URL?
    /// "View in AR" is writing the model's file for AR Quick Look.
    var isPreparingAR = false
    /// Why the model couldn't be prepared for AR.
    var arError: String?
    /// The inspector's pages, kept here so every layout shows the same one.
    var inspectorPath: [InspectorPage] = [] {
        didSet { if case .object(let id)? = inspectorPath.last, editor.selection != id { editor.selection = id } }
    }
    /// The kept plate this plate was reopened from (`KeptPlates`): keeping it again replaces it.
    var keptID: UUID?
    /// The profiles a reopened plate was kept with, chosen again once the engine's profiles load.
    var restoredPicks: ProfilePicks?
    /// A slicer and the choices made with it, as a kept plate remembers them.
    private struct Choices {
        /// Nil while none is chosen yet.
        var slicer: String?
        var picks: ProfilePicks?
        /// The slicer's printer that the saved one stands for, whatever the plate picks.
        var printerProfile: String?
        /// As the plate was reopened with, not checked against the slicer's profiles.
        var isReopened = false
    }
    /// The choices so far; the ones it was reopened with until its slicer's profiles load; and the
    /// ones before another slicer took over while those are still its own.
    private var choicesToKeep: Choices {
        if let before { return before }
        guard profilesState == .loaded else {
            return Choices(slicer: reopenedSlicer, picks: restoredPicks, printerProfile: restoredPrinterProfile, isReopened: true)
        }
        return Choices(slicer: slicer.id, picks: picks, printerProfile: printer.flatMap { profiles.printer(for: $0) })
    }
    var picksToKeep: ProfilePicks? { choicesToKeep.picks }
    var slicerToKeep: String? { choicesToKeep.slicer }
    var printerProfileToKeep: String? { choicesToKeep.printerProfile }
    /// The slicer's printer that the saved one stood for when a reopened plate was kept.
    var restoredPrinterProfile: String?
    /// What tells a plate from the one that was saved.
    struct SavedState {
        var revision = 0
        var settings = CommonSettings()
        var slicer: String?
    }
    /// The plate and settings as they were opened, kept or saved; anything else is unsaved.
    private var clean = SavedState()
    private var sliceTask: Task<Void, Never>?
    /// The folder of the slice in progress, which tells it from an earlier one that was canceled.
    private var slicingFolder: URL?
    private let activity: SliceActivity

    static let importTypes: [UTType] = MeshImport.supportedExtensions.compactMap { UTType(filenameExtension: $0) }

    /// Settings' default material; nil for the one loaded in the printer.
    static var defaultMaterial: String? { UserDefaults.standard.string(forKey: Preferences.defaultMaterialKey) }

    init(title: String, plate: Plate? = nil, slicers: [any PlateSlicing] = SlicerEngines.all,
         printer: PrinterRecord? = nil, printers: PrinterLibrary = .shared,
         defaultMaterial: String? = WorkspaceModel.defaultMaterial, destination: SliceDestination? = nil,
         checker: (any GCodeChecking)? = SlicerEngines.checker, activity: SliceActivity = SliceActivity()) {
        self.title = title
        editor = PlateEditor(plate: plate ?? Plate(machine: Self.machine(for: printer)))
        precondition(!slicers.isEmpty, "a plate needs a slicer")
        self.slicers = slicers
        slicer = slicers[0]
        self.printer = printer
        self.printers = printers
        material = [defaultMaterial, printer?.hardware.loadedMaterial].compactMap(\.self).first { !$0.isEmpty } ?? "PLA"
        self.destination = destination
        self.checker = checker
        self.activity = activity
    }

    /// The bed until the slicer's printers load, which have the one it slices for: the saved
    /// printer's build volume once every side is set, else the Ender-3 Pro's.
    static func machine(for printer: PrinterRecord?) -> ModelViewer.MachineDefinition {
        var machine = ModelViewer.MachineDefinition.ender3Pro
        guard let printer else { return machine }
        machine.name = printer.machine.model ?? printer.name
        if let volume = printer.machine.buildVolume, min(volume.x, volume.y, volume.z) > 0 {
            machine.bedSize = [volume.x, volume.y]
            machine.maxHeight = volume.z
        }
        return machine
    }

    // MARK: Slicers

    /// The slicers to choose from, the plate's own among them; one means that there's no choice. The
    /// others know the plate's printer, which may not be the saved one.
    var slicerChoices: [any PlateSlicing] {
        let isForSavedPrinter = picks.printer.map { $0 == profiles.printer(for: printer) } ?? self.isForSavedPrinter
        return slicers.filter { other in
            if other.id == slicer.id { return true }
            guard let library = libraries[other.id] else { return false }
            if other.id == before?.slicer { return true }
            return (isForSavedPrinter && library.knows(printer)) || picks.printer.map { library.knows($0, of: profiles) } == true
        }
    }

    /// Slices the plate with another slicer from now on: its own profiles most like the ones chosen,
    /// with the shared settings as they are. When it can't tell which of its printers it is, the
    /// plate asks, and the rest follows the answer.
    func chooseSlicer(_ id: String) {
        guard profilesState == .loaded, !isSlicing, id != slicer.id,
              let chosen = slicers.first(where: { $0.id == id }), let library = libraries[id] else { return }
        isSwitching = true
        defer { isSwitching = false }
        let source = choicesToKeep
        // While the plate asks, it has no printer to tell by.
        if before == nil { isForSavedPrinter = printer == nil || picks.printer == profiles.printer(for: printer) }
        let carry = carry ?? SlicerCarry(picks, settings: settings, profiles: profiles)
        slicer = chosen
        profiles = library
        processValues = nil
        slicerChange = nil
        self.carry = nil
        before = nil
        if source.slicer == id {
            // Back while they were still the plate's own choices: nothing was carried yet.
            picks = source.isReopened ? startingPicks() : source.picks ?? ProfilePicks()
            return
        }
        let answer = isForSavedPrinter ? printer.flatMap(library.chosenPrinter) : nil
        if let carried = carry.carried(to: library, for: answer, material: material) {
            take(carried)
        } else if source.picks?.printer == nil {
            picks = ProfilePicks(printer: library.printer(for: printer))
        } else {
            picks = ProfilePicks()
            self.carry = carry
            before = source
        }
    }

    /// The person said which printer it is: the rest of the choices follow.
    private func finish(_ carry: SlicerCarry, for chosen: String) {
        self.carry = nil
        guard let carried = carry.carried(to: profiles, for: chosen, material: material) else { return }
        isSwitching = true
        defer { isSwitching = false }
        take(carried)
    }

    private func take(_ carried: SlicerCarry.Carried) {
        picks = carried.picks
        slicerChange = SlicerChange(slicer: slicer.name, replacements: carried.replacements.compactMap(\.asShown),
                                    droppedSettings: carried.droppedSettings)
    }

    /// Reopens the plate with the slicer it was kept with; nil is the default one.
    func reopen(withSlicer id: String?) {
        let id = id ?? slicers[0].id
        guard let kept = slicers.first(where: { $0.id == id }) else { return }
        slicer = kept
        reopenedSlicer = id
    }

    /// The slicer's profiles, read once. When they can't be, the plate says so.
    private func library(of slicer: any PlateSlicing) async throws -> SlicerProfiles {
        if let library = libraries[slicer.id] { return library }
        do {
            let library = try await slicer.profiles()
            guard !library.printers.isEmpty else { throw ProfilesError.none }
            libraries[slicer.id] = library
            unreadableSlicers.removeAll { $0.id == slicer.id }
            return library
        } catch {
            let unreadable = UnreadableSlicer(id: slicer.id, name: slicer.name, problem: .init(error))
            unreadableSlicers = slicers.compactMap { other in
                other.id == slicer.id ? unreadable : unreadableSlicers.first { $0.id == other.id }
            }
            throw error
        }
    }

    enum ProfilesError: LocalizedError {
        case none
        var errorDescription: String? { String(localized: "The slicer has no printer profiles.") }
    }

    /// Reads the other slicers' profiles, to offer the ones that know the printer. The plate goes on
    /// without one that can't be read, and `library(of:)` has it named.
    private func loadOtherSlicers() async {
        for other in slicers where other.id != slicer.id { _ = try? await library(of: other) }
    }

    // MARK: Profiles

    /// Reads the engine's profiles and picks those for the saved printer. A new plate starts with the
    /// first slicer that knows the printer, a reopened one with its own; when that one's profiles
    /// can't be read, with another.
    func loadProfiles() async {
        guard profilesState != .loaded else { return await loadOtherSlicers() }
        profilesState = .loading
        do {
            let own = try await library(of: slicer)
            if reopenedSlicer == nil, !own.knows(printer) {
                await loadOtherSlicers()
                if let other = slicers.first(where: { libraries[$0.id]?.knows(printer) == true }) { slicer = other }
            }
            profiles = libraries[slicer.id] ?? own
            picks = startingPicks()
        } catch {
            await loadOtherSlicers()
            let readable = slicers.filter { libraries[$0.id] != nil }
            guard let other = readable.first(where: { libraries[$0.id]?.knows(printer) == true }) ?? readable.first,
                  let library = libraries[other.id] else {
                profilesState = .failed(slicer.unavailableReason ?? error.localizedDescription)
                return
            }
            let own = reopenedSlicer == nil ? nil : choicesToKeep
            // Only the saved printer says which of this slicer's printers a kept plate is for.
            if let kept = own?.picks?.printer { isForSavedPrinter = printer != nil && kept == own?.printerProfile }
            slicer = other
            profiles = library
            picks = ProfilePicks(printer: isForSavedPrinter ? library.printer(for: printer) : nil)
            before = own
        }
        if clean.slicer == nil { clean.slicer = slicer.id }
        profilesState = .loaded
        await loadOtherSlicers()
    }

    /// A reopened plate's own profiles, else those for the saved printer. A reopened plate's printer
    /// counts only while the saved one stands for the same printer of the slicer's as when the plate
    /// was kept: its model or nozzle may have changed, and an earlier version may have guessed.
    private func startingPicks() -> ProfilePicks {
        var picks = restoredPicks ?? ProfilePicks()
        let own = profiles.printer(for: printer)
        let isSamePrinter = printer == nil || (own != nil && own == restoredPrinterProfile)
        if !isSamePrinter || picks.printer.flatMap(profiles.printer) == nil { picks.printer = own }
        return picks
    }

    /// Keeps the person's choice with a printer that the slicer doesn't recognize by itself. For
    /// one it does, another choice is for this plate only; so is one made while the slicer that
    /// knows the printer may be one that couldn't be read.
    private func keepPrinterChoice() {
        guard profilesState == .loaded, isForSavedPrinter, let printer, let choice = printerProfile,
              profiles.chosenPrinter(for: printer) != nil || profiles.recognizedPrinter(for: printer) == nil,
              unreadableSlicers.isEmpty || profiles.knows(printer) else { return }
        let other = slicer.id == slicers[0].id ? nil : slicer.id
        printers.setProfile(choice.name, slicer: other, for: printer.id)
        self.printer?.machine.setProfile(choice.name, slicer: other)
    }

    /// The list to choose from before the plate can be sliced, or nil when nothing is open.
    var openQuestion: InspectorPage? {
        guard profilesState == .loaded else { return nil }
        if picks.printer == nil { return .machine }
        if picks.process == nil { return .process }
        return picks.filament == nil ? .filament : nil
    }

    /// What `openQuestion` asks.
    var question: String? {
        if isMissingItsSlicer { return unreadableSlicers.map(\.message).joined(separator: " ") }
        return switch openQuestion {
        case .machine:
            if let printer, isForSavedPrinter {
                String(localized: "Choose which printer \(printer.name) is.", table: "Plate",
                       comment: "Plate: the slicer doesn't know the saved printer; the name the person gave it")
            } else {
                String(localized: "Choose a printer.", table: "Plate", comment: "Plate: no printer to slice for yet, or not the saved one")
            }
        case .process:
            String(localized: "Choose a process.", table: "Plate", comment: "Plate: the slicer names no process to start this printer with")
        case .filament:
            if let material {
                String(localized: "Choose a filament: there's no \(material) for this printer.", table: "Plate",
                       comment: "Plate: the slicer has no filament of the wanted material for the printer; the material, such as PETG")
            } else {
                String(localized: "Choose a filament.", table: "Plate", comment: "Plate: no filament to slice with yet")
            }
        default: nil
        }
    }

    /// What `processValues` depends on: two slicers may give their profiles the same ids.
    struct ProcessSource: Hashable {
        var slicer: String
        var selection: ProfileSelection?
    }

    var processSource: ProcessSource { ProcessSource(slicer: slicer.id, selection: selection) }

    /// Reads what the selected process sets for the common settings, to show beside them.
    func loadProcessValues() async {
        guard let selection, profilesState == .loaded, !isSlicing else { return }
        let source = processSource
        processValues = nil
        let values = try? await slicer.processValues(for: selection)
        guard !Task.isCancelled, source == processSource else { return }
        processValues = values
    }

    var printerProfile: ProfileChoice? { picks.printer.flatMap(profiles.printer) }
    var processChoices: [ProfileChoice] { picks.printer.map(profiles.processes) ?? [] }
    var filamentChoices: [ProfileChoice] { picks.printer.map(profiles.filaments) ?? [] }
    /// The slicer's printers to offer first when it can't tell which one the saved printer is.
    var printerSuggestions: [ProfileChoice] { isForSavedPrinter ? printer.map(profiles.suggestedPrinters) ?? [] : [] }

    /// The printer's own build volume when it's smaller than the one the plate shows, which is its
    /// profile's; nil when everything on the plate is within the printer's reach.
    /// - Parameter reported: what a live connection to the printer says, beside the saved size.
    func smallerVolume(reported: BuildVolume? = nil) -> BuildVolume? {
        guard let printer else { return nil }
        let plate = editor.plate.machine.volume.max
        let own = [printer.machine.buildVolume, reported].compactMap(\.self)
        // A side that isn't set is zero.
        func side(_ axis: KeyPath<BuildVolume, Double>, _ size: Double) -> Double {
            own.map { $0[keyPath: axis] }.filter { $0 > 0 }.reduce(size, min)
        }
        let volume = BuildVolume(x: side(\.x, plate.x), y: side(\.y, plate.y), z: side(\.z, plate.z))
        let isSmaller = !volume.fits(width: plate.x, depth: plate.y) || volume.z < plate.z - 0.5
        return isSmaller ? volume : nil
    }

    // MARK: Unsaved changes

    var stateToSave: SavedState { SavedState(revision: editor.plateRevision, settings: settings, slicer: slicerToKeep) }

    /// The plate as it is now counts as saved: just opened or reopened.
    func markClean() { markSaved(stateToSave) }

    /// The plate as it was in `state` is what was saved: a change since then is unsaved.
    func markSaved(_ state: SavedState) { clean = state }

    /// Closing should ask *Keep this plate?*: there's something on the plate, it changed since
    /// it was opened or kept, and no slice of it was saved into its project.
    var hasUnsavedChanges: Bool {
        guard !editor.plate.objects.isEmpty else { return false }
        if destination != nil, savedFolder != nil, !resultIsStale { return false }
        if let kept = clean.slicer, kept != slicerToKeep { return true }
        return editor.plateRevision != clean.revision || settings != clean.settings
    }

    // MARK: Models

    /// Reads model files off the main actor and adds them to the plate.
    func importFiles(_ urls: [URL]) async {
        isImporting = true
        defer { isImporting = false }
        var all: [ImportedObject] = []
        var failures: [String] = []
        for url in urls {
            do {
                all += try await Task.detached(priority: .userInitiated) {
                    let scoped = url.startAccessingSecurityScopedResource()
                    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                    return try MeshImport.read(contentsOf: url)
                }.value
            } catch {
                failures.append("\(url.lastPathComponent): \(error.localizedDescription)")
            }
        }
        if !all.isEmpty { editor.add(all) }
        importError = failures.isEmpty ? nil : failures.joined(separator: "\n")
    }

    /// A 20 mm calibration cube, so the Workspace works with no files at all (D-36).
    func addTestCube() {
        editor.add([ImportedObject(name: String(localized: "Test cube"), mesh: .box(size: [20, 20, 20]), placement: nil)])
    }

    // MARK: Slicing

    var isSlicing: Bool { if case .slicing = slice { true } else { false } }

    /// Why Slice is unavailable, or nil when it can run.
    var sliceBlocker: String? {
        if let question { return question }
        if editor.plate.objects.isEmpty { return String(localized: "Add a model to slice.") }
        if !editor.plate.allFit { return String(localized: "Move or scale the models so everything fits the build volume.") }
        if case .failed(let reason) = profilesState { return reason }
        if selection == nil { return String(localized: "Loading the slicer's profiles…") }
        return nil
    }

    var canSlice: Bool { sliceBlocker == nil && !isSlicing }

    /// The result no longer matches the plate, the profiles or the settings.
    var resultIsStale: Bool {
        guard case .done = slice else { return false }
        if slicedRevision != editor.plateRevision { return true }
        guard let (slicer, profiles, settings) = slicedWith else { return false }
        return slicer != self.slicer.id || profiles != selection || settings != self.settings
    }

    /// The finished slice, if there is one.
    var result: SliceResult? { if case .done(let r) = slice { r } else { nil } }

    /// A result with G-code: Preview and Print are available.
    var hasGCode: Bool { result?.gcode != nil }

    func startSlice() {
        if let job = beginSlice(ignoringMemoryEstimate: false) { run(job) }
    }

    /// Slices although the slicer's memory estimate is over what the app may use, once the plate is
    /// saved: iOS closes an app that runs out. It slices what was saved, whatever changes meanwhile.
    /// One that can't be saved isn't sliced.
    func sliceAnyway(keepingIn store: KeptPlates) async throws {
        guard let job = beginSlice(ignoringMemoryEstimate: true) else { return }
        do {
            try await store.keep(self)
        } catch {
            if isCurrent(job) {
                activity.end(success: false)
                slice = .idle
            }
            throw error
        }
        if isCurrent(job) { run(job) }
    }

    /// A slice of the plate as it was when it began.
    private struct SliceJob {
        let slicer: any PlateSlicing
        let request: SliceRequest
        let revision: Int
    }

    /// Whether `job` is still the slice in progress: not canceled, nor followed by another.
    private func isCurrent(_ job: SliceJob) -> Bool { isSlicing && slicingFolder == job.request.outputFolder }

    /// Takes the plate as it is and shows that it's being sliced; `run` does it.
    private func beginSlice(ignoringMemoryEstimate: Bool) -> SliceJob? {
        guard canSlice, let selection else { return nil }
        memoryWarning = nil
        let folder = SliceStaging.newFolder()
        slicingFolder = folder
        let request = SliceRequest(plate: editor.plate, profiles: selection, settings: settings,
                                   ignoresMemoryEstimate: ignoringMemoryEstimate, outputFolder: folder)
        let job = SliceJob(slicer: slicer, request: request, revision: editor.plateRevision)
        mode = .prepare
        preview = .none
        check = nil
        isChecking = false
        savedFolder = nil
        saveError = nil
        slice = .slicing(progress: 0, stage: String(localized: "Starting"))
        activity.begin(title: String(localized: "Slicing \(title)")) { [weak self] interruption in
            self?.interrupt(interruption)
        }
        return job
    }

    private func run(_ job: SliceJob) {
        let (slicer, request) = (job.slicer, job.request)
        // Forge's on-device model lets go of its memory while the engine runs (forge D-51).
        NotificationCenter.default.post(name: .forgeSlicingWillStart, object: nil)
        sliceTask = Task {
            defer { NotificationCenter.default.post(name: .forgeSlicingDidEnd, object: nil) }
            do {
                for try await event in slicer.slice(request) {
                    try Task.checkCancellation()
                    switch event {
                    case .progress(let p, let stage):
                        slice = .slicing(progress: p, stage: stage)
                        activity.update(fraction: p, stage: stage)
                    case .finished(let result):
                        activity.end(success: true)
                        slice = .done(result)
                        slicedRevision = job.revision
                        slicedWith = (slicer.id, request.profiles, request.settings)
                        await finish(result, in: request.outputFolder)
                    }
                }
            } catch _ where Task.isCancelled {
                // Whoever canceled it said so on the plate, which may be on a newer slice by now.
            } catch is CancellationError {
                activity.end(success: false)
                slice = .idle
            } catch let warning as MemoryWarning {
                activity.end(success: false)
                slice = .idle
                memoryWarning = warning
            } catch {
                activity.end(success: false)
                let failure = error as? LocalizedError
                slice = .failed(failure?.errorDescription ?? error.localizedDescription, advice: failure?.recoverySuggestion)
            }
        }
    }

    func cancelSlice() {
        sliceTask?.cancel()
        sliceTask = nil
        activity.end(success: false)
        slice = .idle
    }

    private func interrupt(_ interruption: SliceActivity.Interruption) {
        guard isSlicing else { return }
        sliceTask?.cancel()
        sliceTask = nil
        switch interruption {
        case .criticalMemory:
            slice = .failed(SliceFailure.lowMemory.errorDescription ?? "", advice: SliceFailure.lowMemory.recoverySuggestion)
        case .expired:
            slice = .failed(String(localized: "The slice stopped when it ran in the background."),
                            advice: String(localized: "Slice again with Thingforge open."))
        }
    }

    /// Writes `slice.json` and `hardware.md`, saves the slice into the project, and checks
    /// the G-code. The plate may be sliced again meanwhile: the slice is still saved, but `check`,
    /// `isChecking`, `savedFolder` and `saveError` only ever speak about the slice the plate shows.
    private func finish(_ result: SliceResult, in folder: URL) async {
        guard let gcode = result.gcode else { return }
        let created = Date.now
        if let record = SliceRecord(result: result, title: title, printer: printer, created: created), let provenance = result.provenance {
            do {
                try SliceStaging.writeRecord(record, printer: printer, in: folder)
                if let destination {
                    let saved = try await destination.save(
                        folder, named: SliceRecord.folderName(created: created, provenance: provenance))
                    if self.result?.gcode == gcode { savedFolder = saved }
                }
            } catch {
                if self.result?.gcode == gcode { saveError = error.localizedDescription }
            }
        }
        guard let checker, self.result?.gcode == gcode else { return }
        isChecking = true
        let answer: GCodeCheck
        do {
            answer = try await checker.check(gcode, printer: printer)
        } catch {
            answer = GCodeCheck(findings: [.init(severity: .notice, rule: "unchecked",
                                                 message: error.localizedDescription, line: nil)])
        }
        guard self.result?.gcode == gcode else { return }
        check = answer
        isChecking = false
    }

    /// Waits for the slice in progress (tests).
    func waitForSlice() async { await sliceTask?.value }

    // MARK: Preview and hand-off

    /// Reads the G-code for Preview mode (once per slice). The plate may be sliced again meanwhile:
    /// `preview` only ever shows the slice the plate shows.
    func loadPreview() async {
        guard let url = result?.gcode else { preview = .none; return }
        if case .loaded = preview { return }
        preview = .loading
        let read: PreviewState
        do {
            read = .loaded(try await GCodeDocument(contentsOf: url))
        } catch {
            read = .failed(error.localizedDescription)
        }
        guard result?.gcode == url else { return }
        preview = read
    }

    /// Opens the inspector's stack at `page`.
    func show(_ page: InspectorPage) { inspectorPath = [page] }

    /// An open object page follows the selection on the plate, and closes when nothing is selected.
    func followSelection(_ selection: UUID?) {
        guard case .object(let shown)? = inspectorPath.last, shown != selection else { return }
        inspectorPath.removeLast()
        if let selection { inspectorPath.append(.object(selection)) }
    }

    /// The slice's G-code check hasn't answered yet: from the moment the slice ends, before
    /// `isChecking`, until there's a `check`.
    var awaitsCheck: Bool { hasGCode && checker != nil && check == nil }

    /// Why Print can't go ahead, or nil.
    var printBlocker: String? {
        guard hasGCode else { return String(localized: "Slice first.") }
        if resultIsStale { return String(localized: "The plate or its settings changed since this slice. Slice again to print it.") }
        if let check, !check.isPassing { return String(localized: "The G-code check found a problem. Fix it and slice again.") }
        return nil
    }

    /// The slice's G-code, while it can be printed or exported.
    var printableGCode: URL? { printBlocker == nil ? result?.gcode : nil }

    /// The file name the printer or Files gets: the plate and its profiles.
    var gcodeFilename: String {
        let folder = result?.provenance.map { SliceRecord.folderName(created: .now, provenance: $0) }
        return SliceFileName.gcode(title: title, sliceFolder: folder ?? "_plate")
    }
}
