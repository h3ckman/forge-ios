// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Testing
import ModelViewer
import PrinterKit
import ProjectStore
import SlicerKit
@testable import Forge

/// The slicing seam, profile matching, and what a slice writes (forge D-12, D-42).
@Suite("Slicing") @MainActor struct SlicingTests {
    // MARK: Profiles

    /// Some of the printers OrcaSlicer carries, with the beds its profiles give them, and what
    /// `UnknownPrinterTests` needs: a model with two profiles that fit equally, a PETG of the K1's
    /// own, no PETG for the Ender-2 Pro, and no process to start it with.
    static let orcaLike: SlicerProfiles = {
        let source = ProfileSource(engineID: "fakeslicer", folder: nil)
        func printer(_ name: String, id: String? = nil, model: String, nozzle: Double = 0.4, bed: SIMD2<Double>, height: Double,
                     process: String? = "0.20mm Standard @Creality Ender3 Pro") -> PrinterProfile {
            PrinterProfile(id: id ?? name, name: name, vendor: "Creality", model: model, nozzleDiameter: nozzle, defaultProcessID: process,
                           defaultFilamentID: "Generic PLA @System", bedOutline: [[0, 0], [bed.x, 0], bed, [0, bed.y]],
                           printableHeight: height, source: source)
        }
        let printers = [
            // First in the list, as in OrcaSlicer's: what a guess would fall back on.
            printer("Creality CR-10 0.4 nozzle", id: "cr10-0.4", model: "Creality CR-10", bed: [300, 300], height: 400),
            printer("Creality Ender-3 Pro 0.4 nozzle", model: "Creality Ender-3 Pro", bed: [220, 220], height: 250),
            printer("Creality Ender-3 Pro 0.6 nozzle", model: "Creality Ender-3 Pro", nozzle: 0.6, bed: [220, 220], height: 250),
            printer("Creality Ender-3 S1 Pro 0.4 nozzle", model: "Creality Ender-3 S1 Pro", bed: [220, 220], height: 270),
            printer("Creality Ender-3 V2 0.4 nozzle", model: "Creality Ender-3 V2", bed: [220, 220], height: 250),
            printer("Creality Ender-3 V2 0.4 nozzle (Klipper)", model: "Creality Ender-3 V2", bed: [220, 220], height: 250),
            printer("Creality K1 (0.4 nozzle)", model: "Creality K1", bed: [220, 220], height: 250),
            printer("Creality Ender-2 Pro 0.4 nozzle", model: "Creality Ender-2 Pro", bed: [165, 165], height: 180, process: nil),
        ]
        func filament(_ name: String, _ material: String, only: [String]? = nil) -> FilamentProfile {
            FilamentProfile(id: name, name: name, vendor: nil, material: material, compatiblePrinterIDs: only, source: source)
        }
        let special = ["Creality K1 (0.4 nozzle)", "Creality Ender-2 Pro 0.4 nozzle"]
        return SlicerProfiles(ProfileLibrary(
            source: source, printers: printers,
            processes: ["0.12mm Fine @Creality Ender3 Pro", "0.20mm Standard @Creality Ender3 Pro", "0.24mm Draft @Creality Ender3 Pro"]
                .map { ProcessProfile(id: $0, name: $0, vendor: nil, compatiblePrinterIDs: nil, source: source) },
            filaments: [
                filament("Creality Generic PLA", "PLA"),
                filament("Generic PETG @System", "PETG", only: printers.map(\.id).filter { !special.contains($0) }),
                filament("Generic PETG @K1", "PETG", only: ["Creality K1 (0.4 nozzle)"]),
                filament("Generic PLA @System", "PLA"),
                filament("Generic TPU @System", "TPU"),
                filament("Creality Silk Gold", "PLA"),
            ]))
    }()

    nonisolated static func record(model: String? = nil, profile: String? = nil, volume: BuildVolume? = nil, nozzle: Double? = nil,
                       material: String? = nil) -> PrinterRecord {
        PrinterRecord(name: "Ender", connection: .init(connector: ConnectorID("moonraker"), address: "printer.local"),
                      machine: PrinterKit.MachineDefinition(model: model, profile: profile, buildVolume: volume),
                      hardware: HardwareSnapshot(nozzleDiameter: nozzle, loadedMaterial: material))
    }

    /// What a new plate for `record` starts with.
    private static func start(for record: PrinterRecord? = nil) async -> ProfileSelection? {
        let model = WorkspaceModel.test(slicer: FakeSlicer(profiles: orcaLike), printer: record)
        await model.loadProfiles()
        return model.selection
    }

    @Test func noPrinterStartsOnTheEnder3ProWithStandardPLA() async throws {
        let start = await Self.start()
        let selection = try #require(start)
        #expect(selection.printer == "Creality Ender-3 Pro 0.4 nozzle")
        #expect(selection.process == "0.20mm Standard @Creality Ender3 Pro")
        #expect(selection.filament == "Generic PLA @System")
    }

    @Test func savedPrinterProposesItsMachineNozzleAndMaterial() async throws {
        let start = await Self.start(for: Self.record(model: "Ender-3 Pro", nozzle: 0.6, material: "PETG"))
        let selection = try #require(start)
        #expect(selection.printer == "Creality Ender-3 Pro 0.6 nozzle")
        #expect(selection.filament == "Generic PETG @System")
    }

    /// By its name, or by the engine's id, which records saved until now may hold.
    @Test(arguments: ["Creality CR-10 0.4 nozzle", "cr10-0.4"])
    func recordedProfileWins(profile: String) async throws {
        let start = await Self.start(for: Self.record(model: "Ender-3 Pro", profile: profile))
        let selection = try #require(start)
        #expect(selection.printer == "cr10-0.4")
    }

    @Test func exactModelBeatsALongerOne() async {
        let start = await Self.start(for: Self.record(model: "ender 3 pro"))
        #expect(start?.printer == "Creality Ender-3 Pro 0.4 nozzle")
    }

    @Test func choicesStayWhenTheMachineChanges() async throws {
        let model = WorkspaceModel.test(slicer: FakeSlicer(profiles: Self.orcaLike))
        await model.loadProfiles()
        model.picks.process = "0.12mm Fine @Creality Ender3 Pro"
        model.picks.printer = "Creality K1 (0.4 nozzle)"
        #expect(model.selection?.process == "0.12mm Fine @Creality Ender3 Pro")
        #expect(model.selection?.printer == "Creality K1 (0.4 nozzle)")
    }

    /// The slicer says what a filament is made of; its name needn't.
    @Test(arguments: ["Creality Silk Gold": "PLA", "Generic PETG @System": "PETG"])
    func beforePrintingAsksForTheFilamentsMaterial(filament: String, material: String) async {
        let model = WorkspaceModel.test(slicer: FakeSlicer(profiles: Self.orcaLike))
        await model.loadProfiles()
        model.picks.filament = filament
        model.addTestCube()
        model.startSlice()
        await model.waitForSlice()
        #expect(PlateHandOff(model: model).requirements.material == material)
    }

    // MARK: A slice with G-code

    @Test func sliceWritesItsRecordAndSavesIntoTheIteration() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("project-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let modelFile = root.appendingPathComponent("Bracket/v2 taller/stl/bracket.stl")
        try FileManager.default.createDirectory(at: modelFile.deletingLastPathComponent(), withIntermediateDirectories: true)
        let destination = SliceDestination(location: .onThisDevice(root), modelFile: modelFile)
        #expect(destination.folder.lastPathComponent == "v2 taller")

        let printer = Self.record(model: "Ender-3 Pro", nozzle: 0.4, material: "PLA")
        let model = WorkspaceModel.test(slicer: FakeSlicer(profiles: Self.orcaLike), printer: printer,
                                        destination: destination, checker: FakeChecker(findings: []))
        await model.loadProfiles()
        model.addTestCube()
        model.settings.layerHeight = 0.16
        model.startSlice()
        await model.waitForSlice()

        let result = try #require(model.result)
        #expect(model.hasGCode)
        #expect(model.printBlocker == nil)
        #expect(model.check == GCodeCheck(findings: []))
        let saved = try #require(model.savedFolder)
        #expect(saved.deletingLastPathComponent().lastPathComponent == "slices")
        #expect(saved.lastPathComponent.contains("_fakeslicer-1.0_0.20-standard_generic-pla"))
        for name in ["model.gcode", "slice.json", "hardware.md"] {
            #expect(FileManager.default.fileExists(atPath: saved.appendingPathComponent(name).path), "\(name)")
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let record = try decoder.decode(SliceRecord.self, from: Data(contentsOf: saved.appendingPathComponent("slice.json")))
        #expect(record.engine.id == "fakeslicer")
        #expect(record.slicerKit.version == "0.0.1")
        #expect(record.profiles.map(\.kind) == ["printer", "process", "filament"])
        #expect(record.settingsHash == result.provenance?.settingsHash)
        #expect(record.common == CommonSettings(layerHeight: 0.16))
        #expect(record.printer?.hardware.loadedMaterial == "PLA")
        #expect(record.gcode == "model.gcode")
        let hardware = try String(contentsOf: saved.appendingPathComponent("hardware.md"), encoding: .utf8)
        #expect(hardware.contains("Material: PLA"))
        #expect(model.gcodeFilename.hasSuffix(".gcode"))

        model.editor.nudge(dx: 5, dy: 0)
        #expect(model.printBlocker != nil)  // stale: slice again before printing
    }

    @Test func failingCheckBlocksPrint() async throws {
        let model = WorkspaceModel.test(slicer: FakeSlicer(profiles: Self.orcaLike), checker: FakeChecker(findings: [
            .init(severity: .failure, rule: "inside_bed", message: "Extrudes outside the bed", line: 12),
        ]))
        await model.loadProfiles()
        model.addTestCube()
        model.startSlice()
        await model.waitForSlice()
        #expect(model.check?.isPassing == false)
        #expect(model.printBlocker != nil)
    }

    /// The slicer says how much is missing only when that explains it (`failureReason`).
    @Test("A slice stopped for memory says what happened and what to try, and the plate can slice again", arguments: [
        SlicingSession.Error.insufficientMemory(estimated: 1_800_000_000, available: 900_000_000),
        .insufficientMemory(estimated: 400_000_000, available: 900_000_000),
        .insufficientMemory(estimated: 0, available: 0),
    ])
    func sliceStoppedForMemory(_ error: SlicingSession.Error) async throws {
        let model = WorkspaceModel.test(slicer: FakeSlicer(profiles: Self.orcaLike, failure: (objectCount: 2, error: error)))
        await model.loadProfiles()
        model.addTestCube()
        model.addTestCube()
        model.startSlice()
        await model.waitForSlice()
        guard case .failed(let message, let advice) = model.slice else {
            Issue.record("not stopped: \(model.slice)")
            return
        }
        #expect(message == "There isn’t enough memory to slice this plate.")
        #expect(advice == "Try fewer objects, a simplified model, or supports off; close other apps and try again.")

        // Everything is still on the plate, and following the advice works.
        #expect(model.editor.plate.objects.count == 2)
        #expect(!model.isSlicing)
        #expect(!model.hasGCode)
        #expect(model.canSlice)
        model.editor.remove(try #require(model.editor.plate.objects.last?.id))
        model.startSlice()
        await model.waitForSlice()
        #expect(model.hasGCode)
    }

    // MARK: Two slices, one after the other

    @Test("An earlier slice's check, answering late, says nothing about the new slice")
    func earlierCheckDoesNotUnlockTheNewSlice() async throws {
        let checker = SlowChecker()
        let model = try await Self.checking(checker)
        let handOff = PlateHandOff(model: model, store: PrinterStore())
        let first = await Self.end(ofSliceIn: model)

        model.startSlice()
        await checker.answer(0)
        await first.value
        let second = await Self.end(ofSliceIn: model)
        try await Self.settle { await checker.asked == 2 }
        let gcode = try #require(model.printableGCode)
        #expect(model.check == nil)
        #expect(model.isChecking)
        #expect(handOff.startBlocker(for: gcode) != nil, "the new slice's own check hasn't answered")

        await checker.answer(1)
        await second.value
        #expect(model.check == GCodeCheck(findings: []))
        #expect(!model.isChecking)
        #expect(handOff.startBlocker(for: gcode) == nil)
    }

    @Test("An earlier slice's check that passes last doesn't replace the new slice's failure")
    func earlierCheckDoesNotReplaceAFailure() async throws {
        let checker = SlowChecker()
        let model = try await Self.checking(checker)
        let first = await Self.end(ofSliceIn: model)

        model.startSlice()
        let second = await Self.end(ofSliceIn: model)
        try await Self.settle { await checker.asked == 2 }
        await checker.answer(1, findings: [.init(severity: .failure, rule: "inside_bed", message: "Extrudes outside the bed", line: 12)])
        await second.value
        #expect(model.printBlocker != nil)

        await checker.answer(0)
        await first.value
        #expect(model.check?.isPassing == false)
        #expect(model.printBlocker != nil)
    }

    @Test("Slicing again while the earlier slice is being checked: nothing is being checked until the new one is")
    func newSliceIsNotBeingChecked() async throws {
        let checker = SlowChecker()
        let model = try await Self.checking(checker)
        model.startSlice()
        #expect(!model.isChecking)
        await checker.answer()
        await model.waitForSlice()
    }

    @Test("An earlier slice, saved after a new one began, isn't named as the new one's folder")
    func earlierSaveStaysWithItsSlice() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("project-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let modelFile = root.appendingPathComponent("Bracket/bracket.stl")
        try FileManager.default.createDirectory(at: modelFile.deletingLastPathComponent(), withIntermediateDirectories: true)
        let model = WorkspaceModel.test(slicer: FakeSlicer(profiles: Self.orcaLike, endlessObjectCount: 2),
                                        destination: SliceDestination(location: .onThisDevice(root), modelFile: modelFile))
        await model.loadProfiles()
        model.addTestCube()
        model.startSlice()
        let first = await Self.end(ofSliceIn: model)
        while model.result == nil { await Task.yield() }
        model.addTestCube()
        model.startSlice()
        await first.value
        #expect(model.isSlicing)
        #expect(model.savedFolder == nil)
        #expect(model.saveError == nil)
        let slices = root.appendingPathComponent("Bracket/slices")
        #expect(try FileManager.default.contentsOfDirectory(atPath: slices.path).count == 1, "the earlier slice is still saved")
        model.cancelSlice()
    }

    @Test("An earlier slice's G-code, read late, isn't shown as the new slice's preview")
    func earlierPreviewStaysWithItsSlice() async throws {
        let model = WorkspaceModel.test(slicer: FakeSlicer(profiles: Self.orcaLike, endlessObjectCount: 2))
        await model.loadProfiles()
        model.addTestCube()
        model.startSlice()
        await model.waitForSlice()
        let reading = Task { await model.loadPreview() }
        while case .none = model.preview { await Task.yield() }
        guard case .loading = model.preview else {
            Issue.record("the G-code was read before the new slice began: \(model.preview)")
            return
        }
        model.addTestCube()
        model.startSlice()
        await reading.value
        guard case .none = model.preview else {
            Issue.record("the new slice shows the earlier one's preview: \(model.preview)")
            return
        }
        model.cancelSlice()
    }

    /// A plate whose first slice is done and being checked.
    private static func checking(_ checker: SlowChecker) async throws -> WorkspaceModel {
        let model = WorkspaceModel.test(slicer: FakeSlicer(profiles: orcaLike), checker: checker)
        await model.loadProfiles()
        model.addTestCube()
        model.startSlice()
        try await settle { await checker.asked == 1 }
        try #require(model.isChecking)
        return model
    }

    /// Ends when the slice that's running now has ended, its check included, whatever is sliced after it.
    private static func end(ofSliceIn model: WorkspaceModel) async -> Task<Void, Never> {
        var isWaiting = false
        let end = Task {
            isWaiting = true
            await model.waitForSlice()
        }
        while !isWaiting { await Task.yield() }
        return end
    }

    /// Waits until `ready` holds, at most about three seconds.
    private static func settle(until ready: () async -> Bool) async throws {
        for _ in 0..<150 {
            if await ready() { return }
            try await Task.sleep(for: .milliseconds(20))
        }
        Issue.record("it never came")
    }

    @Test func changedSettingsMakeTheResultStale() async throws {
        let model = WorkspaceModel.test(slicer: FakeSlicer(profiles: Self.orcaLike))
        await model.loadProfiles()
        model.addTestCube()
        model.startSlice()
        await model.waitForSlice()
        #expect(!model.resultIsStale)
        model.settings.infillDensity = 40
        #expect(model.resultIsStale)
        model.settings = CommonSettings()
        #expect(!model.resultIsStale)
        model.picks.process = "0.12mm Fine @Creality Ender3 Pro"
        #expect(model.resultIsStale)
    }

    // MARK: SlicerKit

    @Test func objectsGoToTheEngineRelativeToTheBedsCenter() {
        var plate = ModelViewer.Plate()  // Ender-3 Pro: 220 × 220
        plate.objects = [PlateObject(name: "Cube", mesh: .box(size: [20, 20, 20]),
                                     transform: ObjectTransform(position: [120, 110, 10], scale: [2, 2, 2]))]
        let models = EngineSlicer.plate(plate).models
        #expect(models.count == 1)
        #expect(models[0].name == "Cube")
        let c = models[0].transform.columns
        #expect(abs(c[12] - 10) < 1e-4 && abs(c[13]) < 1e-4 && abs(c[14] - 10) < 1e-4)  // 10 mm right of center
        #expect(abs(c[0] - 2) < 1e-6)  // scale carried
    }

    @Test func commonSettingsUseSlicerKitsNames() {
        let common = EngineSlicer.common(CommonSettings(layerHeight: 0.28, infillDensity: 20, supports: .tree))
        #expect(common[.layerHeight] == .millimeters(0.28))
        #expect(common[.infillDensity] == .percent(20))
        #expect(common[.supports] == .choice("tree"))
        #expect(EngineSlicer.common(CommonSettings()).isEmpty)
    }

    @Test func processValuesComeBackThroughTheSchema() {
        let schema = SettingsSchema(version: "1", groups: [.init(id: "g", label: "G", settings: [
            .init(key: "lh", kind: .float, label: "Layer", common: .layerHeight),
            .init(key: "fill", kind: .percent, label: "Fill", common: .infillDensity),
            .init(key: "sup_on", kind: .bool, label: "Supports", common: .supports),
            .init(key: "sup_style", kind: .enumeration,
                  options: [.init(value: "a", label: "A", common: "normal"), .init(value: "b", label: "B", common: "tree")],
                  label: "Style", common: .supports),
        ])])
        let on = EngineSlicer.common(from: ["lh": "0.24", "fill": "15%", "sup_on": "1", "sup_style": "b"], schema: schema)
        #expect(on == CommonSettings(layerHeight: 0.24, infillDensity: 15, supports: .tree))
        let off = EngineSlicer.common(from: ["lh": "0.2", "fill": "20", "sup_on": "0", "sup_style": "b"], schema: schema)
        #expect(off == CommonSettings(layerHeight: 0.2, infillDensity: 20, supports: .off))
        #expect(EngineSlicer.common(from: [:], schema: schema).isEmpty)
    }

    @Test func layerHeightsFollowTheNozzle() {
        #expect(PlateSettingsFormView.layerHeights(nozzle: 0.4) == [0.08, 0.12, 0.16, 0.2, 0.24, 0.28, 0.32])
        #expect(PlateSettingsFormView.layerHeights(nozzle: 0.2).max() == 0.16)
    }

    @Test func guardUsesTheSavedPrintersVolumeAndBlocksColdExtrusion() async throws {
        let printer = PrinterRecord(name: "Ender", connection: .init(connector: ConnectorID("moonraker"), address: "printer.local"),
                                    machine: PrinterKit.MachineDefinition(buildVolume: BuildVolume(x: 235, y: 235, z: 250)),
                                    hardware: HardwareSnapshot(nozzleDiameter: 0.4))
        let configuration = GuardChecker.configuration(for: printer)
        #expect(configuration.maximumZ == 250)
        #expect(configuration.bedShape?.count == 4)
        #expect(configuration.nozzleDiameter == 0.4)

        let url = FileManager.default.temporaryDirectory.appendingPathComponent("cold-\(UUID().uuidString).gcode")
        defer { try? FileManager.default.removeItem(at: url) }
        try Data("G28\nG90\nM83\nG1 X10 Y10 Z0.2 F3000\nG1 X50 Y10 E2 F1200\n".utf8).write(to: url)
        let check = try await GuardChecker().check(url, printer: printer)
        #expect(!check.isPassing)
        #expect(check.findings.contains { $0.rule == "heats_before_extruding" && $0.severity == .failure })
    }
}

/// A slicer that writes a few lines of G-code, the number of objects among them, so the parts after
/// the engine can be tested and two plates' files told apart.
struct FakeSlicer: PlateSlicing {
    var id = "fakeslicer"
    var name = "FakeSlicer"
    var isPrerelease = false
    var profiles: SlicerProfiles
    /// Its profiles can't be read.
    var profilesError: CocoaError?
    /// Whether its profiles can't be read this time.
    var isUnreadable: (@Sendable () -> Bool)?
    /// Its memory estimate is over what the app may use; a slice that says to go on ignores it.
    var memoryWarning: MemoryWarning?
    /// Runs as a slice starts.
    var onSlice: (@Sendable (SliceRequest) -> Void)?
    /// A plate of this many objects is never finished: its slice runs until it's canceled.
    var endlessObjectCount: Int?
    /// The slice of a plate of this many objects stops halfway with this error.
    var failure: (objectCount: Int, error: SlicingSession.Error)?
    var version: String { "1.0" }
    var isStandIn: Bool { false }
    var unavailableReason: String? { nil }

    func profiles() async throws -> SlicerProfiles {
        if let profilesError { throw profilesError }
        if isUnreadable?() == true { throw CocoaError(.fileReadCorruptFile) }
        return profiles
    }

    func processValues(for selection: ProfileSelection) async throws -> CommonSettings {
        CommonSettings(layerHeight: 0.2, infillDensity: 15, supports: .normal)
    }

    func slice(_ request: SliceRequest) -> AsyncThrowingStream<SliceEvent, Error> {
        onSlice?(request)
        return AsyncThrowingStream { continuation in
            do {
                if let memoryWarning, !request.ignoresMemoryEstimate { throw memoryWarning }
                try FileManager.default.createDirectory(at: request.outputFolder, withIntermediateDirectories: true)
                let gcode = request.outputFolder.appendingPathComponent("model.gcode")
                try Data("G28\nG1 Z0.2 F600\n; objects = \(request.plate.objects.count)\n; CONFIG_BLOCK_START\n; layer_height = 0.2\n; CONFIG_BLOCK_END\n".utf8).write(to: gcode)
                continuation.yield(.progress(0.5, "Slicing layers"))
                if request.plate.objects.count == endlessObjectCount { return }
                if let failure, request.plate.objects.count == failure.objectCount { throw failure.error }
                continuation.yield(.finished(SliceResult(
                    duration: 600, filamentGrams: 3, filamentMeters: 1, layers: 100, slicer: name, slicerVersion: version,
                    warnings: [], gcode: gcode,
                    provenance: SliceProvenance(
                        engineID: id, engineName: name, engineVersion: version, engineRevision: 1,
                        engineLicense: "MPL-2.0", kitVersion: "0.0.1",
                        profiles: [.init(kind: "printer", id: request.profiles.printer,
                                         name: profiles.printer(request.profiles.printer)?.name ?? request.profiles.printer),
                                   .init(kind: "process", id: request.profiles.process, name: request.profiles.process),
                                   .init(kind: "filament", id: request.profiles.filament, name: request.profiles.filament)],
                        settingsHash: String(repeating: "a", count: 64)),
                    settings: request.settings, material: profiles.filaments(for: request.profiles.printer)
                        .first { $0.id == request.profiles.filament }?.material)))
                continuation.finish()
            } catch {
                continuation.finish(throwing: error)
            }
        }
    }
}

/// A check that answers only when the test says so: every one at once, or each by its number, the
/// first check asked for being 0.
actor SlowChecker: GCodeChecking {
    private var isHeld = true
    private var waiting: [Int: CheckedContinuation<GCodeCheck, Never>] = [:]
    /// How many checks have been asked for.
    private(set) var asked = 0

    func check(_ gcode: URL, printer: PrinterRecord?) async throws -> GCodeCheck {
        let number = asked
        asked += 1
        guard isHeld else { return GCodeCheck(findings: []) }
        return await withCheckedContinuation { waiting[number] = $0 }
    }

    func answer() {
        isHeld = false
        waiting.values.forEach { $0.resume(returning: GCodeCheck(findings: [])) }
        waiting = [:]
    }

    func answer(_ number: Int, findings: [GCodeCheck.Finding] = []) {
        waiting.removeValue(forKey: number)?.resume(returning: GCodeCheck(findings: findings))
    }
}

struct FakeChecker: GCodeChecking {
    var findings: [GCodeCheck.Finding]
    func check(_ gcode: URL, printer: PrinterRecord?) async throws -> GCodeCheck { GCodeCheck(findings: findings) }
}
