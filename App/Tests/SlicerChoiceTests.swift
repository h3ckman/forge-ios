// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import PrinterKit
import SlicerKit
import Synchronization
import Testing
@testable import Forge

/// Two slicers behind one plate: which it starts with, switching, what's kept, and the memory
/// warning (h3ckman/forge-ios#498).
@Suite("Choosing a slicer") @MainActor struct SlicerChoiceTests {
    static let orca = FakeSlicer(id: "orcaslicer", name: "OrcaSlicer", profiles: SlicingTests.orcaLike)
    static let prusa = FakeSlicer(id: "prusaslicer", name: "PrusaSlicer", isPrerelease: true, profiles: prusaLike)
    static let standard = "Prusa CORE One & One+ 0.4"

    /// What PrusaSlicer has that these tests need: an Ender-3 Pro under its own profile names, a
    /// CORE One with two 0.4 mm nozzles, and a MINI that names no process to start with.
    static let prusaLike: SlicerProfiles = {
        let source = ProfileSource(engineID: "prusaslicer", folder: nil)
        func printer(_ name: String, vendor: String, model: String, bed: SIMD2<Double>, height: Double, process: String?) -> PrinterProfile {
            PrinterProfile(id: name, name: name, vendor: vendor, model: model, nozzleDiameter: 0.4, defaultProcessID: process,
                           defaultFilamentID: "Generic PLA", bedOutline: [[0, 0], [bed.x, 0], bed, [0, bed.y]],
                           printableHeight: height, source: source)
        }
        return SlicerProfiles(ProfileLibrary(
            source: source,
            printers: [
                printer(standard + " HF", vendor: "Prusa Research", model: "CORE One", bed: [250, 220], height: 270, process: "0.20mm BALANCED"),
                printer(standard, vendor: "Prusa Research", model: "CORE One", bed: [250, 220], height: 270, process: "0.20mm BALANCED"),
                printer("Prusa MINI 0.4", vendor: "Prusa Research", model: "MINI", bed: [180, 180], height: 180, process: nil),
                printer("Ender-3 Pro", vendor: "Creality", model: "Ender-3 Pro", bed: [220, 220], height: 250, process: "0.20mm BALANCED"),
            ],
            processes: ["0.12mm DETAIL", "0.20mm BALANCED", "0.28mm DRAFT"]
                .map { ProcessProfile(id: $0, name: $0, vendor: nil, compatiblePrinterIDs: nil, source: source) },
            filaments: [("Generic PLA", "PLA"), ("Generic PETG", "PETG"), ("Generic TPU", "TPU")]
                .map { FilamentProfile(id: $0, name: $0, vendor: nil, material: $1, compatiblePrinterIDs: nil, source: source) }))
    }()

    static func plate(for record: PrinterRecord? = nil, in library: PrinterLibrary? = nil,
                      slicers: [any PlateSlicing]? = nil) async -> WorkspaceModel {
        let model = WorkspaceModel(title: "Test", slicers: slicers ?? [orca, prusa], printer: record,
                                   printers: library ?? PrinterLibrary(records: [record].compactMap(\.self)), defaultMaterial: nil,
                                   checker: nil, activity: SliceActivity(isEnabled: false))
        await model.loadProfiles()
        model.addTestCube()
        return model
    }

    // MARK: Which one it starts with

    @Test("The first slicer when both know the printer, else the one that does", arguments: [
        (nil, "orcaslicer", ["orcaslicer", "prusaslicer"]),
        (SlicingTests.record(model: "Ender-3 Pro"), "orcaslicer", ["orcaslicer", "prusaslicer"]),
        (SlicingTests.record(model: "Creality K1"), "orcaslicer", ["orcaslicer"]),
        (SlicingTests.record(model: "CORE One"), "prusaslicer", ["prusaslicer"]),
        // Nobody knows it: the first slicer asks, as it does alone.
        (SlicingTests.record(model: "Voron 2.4"), "orcaslicer", ["orcaslicer"]),
    ] as [(PrinterRecord?, String, [String])])
    func start(record: PrinterRecord?, slicer: String, choices: [String]) async {
        let model = await Self.plate(for: record)
        #expect(model.profilesState == .loaded)
        #expect(model.slicer.id == slicer)
        #expect(model.slicerChoices.map(\.id) == choices)
        #expect(model.slicerChange == nil)
    }

    @Test("A slicer that can't be read leaves the other one working")
    func brokenSecondSlicer() async {
        var broken = Self.prusa
        broken.profilesError = CocoaError(.fileReadCorruptFile)
        let model = await Self.plate(slicers: [Self.orca, broken])
        #expect(model.canSlice)
        #expect(model.slicerChoices.map(\.id) == ["orcaslicer"])
    }

    @Test("A beta says so in its name")
    func beta() {
        #expect(Self.orca.title == "OrcaSlicer")
        #expect(Self.prusa.title == "PrusaSlicer Beta")
    }

    // MARK: Switching

    @Test("Switching finds the new slicer's own profiles, keeps the shared settings, and says what it changed")
    func switching() async throws {
        let model = await Self.plate(for: SlicingTests.record(model: "Ender-3 Pro", material: "PETG"))
        let settings = CommonSettings(layerHeight: 0.16, infillDensity: 35, supports: .tree)
        model.settings = settings
        model.chooseSlicer("prusaslicer")

        #expect(model.slicer.id == "prusaslicer")
        #expect(model.selection == ProfileSelection(printer: "Ender-3 Pro", process: "0.20mm BALANCED", filament: "Generic PETG"))
        #expect(model.settings == settings)
        #expect(model.canSlice)
        let change = try #require(model.slicerChange)
        #expect(change.slicer == "PrusaSlicer")
        #expect(change.replacements == [
            .init(kind: .printer, from: "Creality Ender-3 Pro 0.4 nozzle", to: "Ender-3 Pro"),
            .init(kind: .process, from: "0.20mm Standard", to: "0.20mm BALANCED"),
        ], "names as the rows show them, and none for a filament that reads the same")

        model.chooseSlicer("orcaslicer")
        #expect(model.slicer.id == "orcaslicer")
        #expect(model.selection?.printer == "Creality Ender-3 Pro 0.4 nozzle")
        #expect(model.selection?.filament == "Generic PETG @System")
        #expect(model.settings == settings)
        #expect(model.slicerChange?.slicer == "OrcaSlicer")
    }

    @Test("The note goes once the person chooses for themself")
    func noteGoes() async {
        let model = await Self.plate()
        model.chooseSlicer("prusaslicer")
        #expect(model.slicerChange != nil)
        model.picks.process = "0.12mm DETAIL"
        #expect(model.slicerChange == nil)
    }

    @Test("A slice made with one slicer is old news after a switch")
    func staleResult() async {
        let model = await Self.plate()
        model.startSlice()
        await model.waitForSlice()
        #expect(model.result?.slicer == "OrcaSlicer")
        #expect(!model.resultIsStale)
        model.chooseSlicer("prusaslicer")
        #expect(model.resultIsStale)
        model.startSlice()
        await model.waitForSlice()
        #expect(model.result?.slicer == "PrusaSlicer")
        #expect(model.result?.provenance?.engineID == "prusaslicer")
    }

    // MARK: Asking which printer

    @Test("Two nozzles of one size: it asks once, and the next plate has the answer")
    func asksOnce() async throws {
        let library = PrinterLibrary(records: [SlicingTests.record(model: "CORE One", nozzle: 0.4)])
        let model = await Self.plate(for: library.selected, in: library)
        #expect(model.openQuestion == .machine)
        #expect(model.printerSuggestions.map(\.name) == [Self.standard + " HF", Self.standard])
        model.picks.printer = Self.standard
        #expect(model.canSlice)

        let next = await Self.plate(for: library.selected, in: library)
        #expect(next.openQuestion == nil)
        #expect(next.picks.printer == Self.standard)
    }

    @Test("Each slicer's answer for a printer is its own")
    func answersStayApart() async {
        // The first slicer doesn't know it by name, and was told; the second has two that fit.
        let library = PrinterLibrary(records: [SlicingTests.record(model: "CORE One", profile: UnknownPrinterTests.cr10)])
        let model = await Self.plate(for: library.selected, in: library)
        #expect(model.slicer.id == "orcaslicer", "it has an answer for this printer")
        #expect(model.slicerChoices.map(\.id) == ["orcaslicer", "prusaslicer"])
        model.chooseSlicer("prusaslicer")
        #expect(model.openQuestion == .machine)
        model.picks.printer = Self.standard
        #expect(library.selected?.machine.profile == UnknownPrinterTests.cr10)

        let next = await Self.plate(for: library.selected, in: library)
        #expect(next.slicer.id == "orcaslicer")
        next.chooseSlicer("prusaslicer")
        #expect(next.openQuestion == nil, "it was answered")
        #expect(next.picks.printer == Self.standard)
    }

    @Test("A printer picked for this plate only is the one that carries, not the saved printer's answer")
    func carriesThePlatesOwnPrinter() async throws {
        var record = SlicingTests.record(model: "Ender-3 Pro")
        record.machine.setProfile(Self.standard, slicer: "prusaslicer")
        let library = PrinterLibrary(records: [record])
        let model = await Self.plate(for: record, in: library)
        model.picks.printer = "cr10-0.4"
        model.chooseSlicer("prusaslicer")
        #expect(model.openQuestion == .machine, "it has no CR-10, and the plate isn't for the saved printer")
        model.picks.printer = "Prusa MINI 0.4"
        #expect(library.selected?.machine.otherProfiles == ["prusaslicer": Self.standard], "the choice is for this plate only")
    }

    @Test("While it asks, switching back gives the plate as it was")
    func backWhileAsking() async {
        let library = PrinterLibrary(records: [SlicingTests.record(model: "CORE One", profile: UnknownPrinterTests.cr10)])
        let model = await Self.plate(for: library.selected, in: library)
        model.picks.process = "0.12mm Fine @Creality Ender3 Pro"
        let before = model.picks
        model.chooseSlicer("prusaslicer")
        #expect(model.openQuestion == .machine)
        #expect(model.slicerChoices.count == 2)
        model.chooseSlicer("orcaslicer")
        #expect(model.picks == before)
        #expect(model.openQuestion == nil)
    }

    @Test("Once answered, the process and the filament come along")
    func carriesAfterTheAnswer() async throws {
        let library = PrinterLibrary(records: [SlicingTests.record(model: "CORE One", profile: UnknownPrinterTests.cr10)])
        let model = await Self.plate(for: library.selected, in: library)
        model.picks.process = "0.12mm Fine @Creality Ender3 Pro"
        model.picks.filament = "Generic TPU @System"
        model.chooseSlicer("prusaslicer")
        model.picks.printer = Self.standard
        #expect(model.selection == ProfileSelection(printer: Self.standard, process: "0.12mm DETAIL", filament: "Generic TPU"))
        #expect(model.slicerChange?.replacements.contains(.init(kind: .process, from: "0.12mm Fine", to: "0.12mm DETAIL")) == true)
    }

    @Test("A printer that names no process to start with: the plate shows the list")
    func noDefaultProcess() async {
        let model = await Self.plate(for: SlicingTests.record(model: "MINI", nozzle: 0.4))
        #expect(model.slicer.id == "prusaslicer")
        #expect(model.picks.printer == "Prusa MINI 0.4")
        #expect(model.openQuestion == .process)
        #expect(!model.processChoices.isEmpty)
    }

    // MARK: Kept plates

    @Test("A kept plate reopens with its slicer")
    func keptPlate() async throws {
        let store = KeptPlatesTests.store()
        defer { try? FileManager.default.removeItem(at: store.folder) }
        let model = await Self.plate()
        model.markClean()
        model.chooseSlicer("prusaslicer")
        #expect(model.hasUnsavedChanges, "closing would forget the switch")
        let kept = try await store.keep(model)

        let reread = KeptPlates(folder: store.folder)
        let reopened = try await reread.restore(try #require(reread.plates.first), printers: PrinterLibrary(records: []),
                                                slicers: [Self.orca, Self.prusa], activity: SliceActivity(isEnabled: false))
        #expect(reopened.slicer.id == "prusaslicer")
        // Kept again before anything loaded, it's still that slicer's.
        let again = try await store.keep(reopened)
        #expect(again.profiles == kept.profiles)
        await reopened.loadProfiles()
        #expect(reopened.slicer.id == "prusaslicer")
        #expect(reopened.selection == model.selection)
        #expect(!reopened.hasUnsavedChanges)
    }

    @Test("A plate kept before there was a choice opens with the first slicer")
    func olderKeptPlate() async throws {
        let store = KeptPlatesTests.store()
        defer { try? FileManager.default.removeItem(at: store.folder) }
        // Only the second slicer knows this printer, so a new plate would start with that one.
        let record = SlicingTests.record(model: "CORE One")
        let model = await Self.plate(for: record, slicers: [Self.orca])
        let kept = try await store.keep(model)
        let file = store.directory(for: kept).appending(path: KeptPlates.recordFile)
        var json = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
        json["slicer"] = nil
        try JSONSerialization.data(withJSONObject: json).write(to: file)

        let reread = KeptPlates(folder: store.folder)
        let reopened = try await reread.restore(try #require(reread.plates.first), printers: PrinterLibrary(records: [record]),
                                                slicers: [Self.orca, Self.prusa], activity: SliceActivity(isEnabled: false))
        await reopened.loadProfiles()
        #expect(reopened.slicer.id == "orcaslicer")
    }

    @Test("A plate kept before its slicer was chosen starts as a new one does")
    func keptBeforeLoading() async throws {
        let store = KeptPlatesTests.store()
        defer { try? FileManager.default.removeItem(at: store.folder) }
        let record = SlicingTests.record(model: "CORE One")
        let model = WorkspaceModel(title: "Test", slicers: [Self.orca, Self.prusa], printer: record,
                                   printers: PrinterLibrary(records: [record]), defaultMaterial: nil,
                                   checker: nil, activity: SliceActivity(isEnabled: false))
        model.addTestCube()
        let kept = try await store.keep(model)
        let reopened = try await store.restore(kept, printers: PrinterLibrary(records: [record]),
                                               slicers: [Self.orca, Self.prusa], activity: SliceActivity(isEnabled: false))
        await reopened.loadProfiles()
        #expect(reopened.slicer.id == "prusaslicer")
    }

    @Test("A profile's short name leaves out what it's for", arguments: [
        ("0.20mm Standard @Creality Ender3 Pro", "0.20mm Standard"), ("Generic PLA @System", "Generic PLA"),
        ("Generic PLA", "Generic PLA"), ("@Mine", "@Mine"), ("", ""),
    ])
    func shortName(name: String, short: String) {
        #expect(ProfileChoice(id: "x", name: name).shortName == short)
    }

    // MARK: Memory

    @Test("Slicing anyway saves the plate before the slice starts")
    func savedFirst() async throws {
        let store = KeptPlatesTests.store()
        defer { try? FileManager.default.removeItem(at: store.folder) }
        let folder = store.folder
        let savedAtStart = Mutex<Int?>(nil)
        var slicer = Self.orca
        slicer.memoryWarning = MemoryWarning(needed: 2, available: 1)
        slicer.onSlice = { request in
            guard request.ignoresMemoryEstimate else { return }
            savedAtStart.withLock { $0 = KeptPlatesTests.recordsOnDisk(in: folder) }
        }
        let model = await Self.plate(slicers: [slicer])
        model.startSlice()
        await model.waitForSlice()
        #expect(KeptPlatesTests.recordsOnDisk(in: folder) == 0, "nothing is saved until the person goes on")
        try await model.sliceAnyway(keepingIn: store)
        await model.waitForSlice()
        #expect(savedAtStart.withLock(\.self) == 1)
        #expect(model.result != nil)
    }

    @Test("A plate that can't be saved isn't sliced anyway")
    func notSavedNotSliced() async throws {
        let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try Data("a file, not a folder".utf8).write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }
        let model = await Self.plate(slicers: [Self.orca])
        await #expect(throws: (any Error).self) { try await model.sliceAnyway(keepingIn: KeptPlates(folder: file)) }
        #expect(model.slice == .idle)
    }

    @Test("Over the memory estimate it warns, and slices when the person says so", arguments: ["orcaslicer", "prusaslicer"])
    func memoryWarning(_ id: String) async throws {
        let store = KeptPlatesTests.store()
        defer { try? FileManager.default.removeItem(at: store.folder) }
        var slicer = id == Self.prusa.id ? Self.prusa : Self.orca
        slicer.memoryWarning = MemoryWarning(needed: 3_000_000_000, available: 1_000_000_000)
        let model = await Self.plate(slicers: [slicer])
        model.startSlice()
        await model.waitForSlice()
        #expect(model.memoryWarning == slicer.memoryWarning)
        #expect(model.slice == .idle, "nothing failed yet")
        #expect(model.canSlice)

        model.memoryWarning = nil
        try await model.sliceAnyway(keepingIn: store)
        await model.waitForSlice()
        #expect(model.hasGCode)
        #expect(model.memoryWarning == nil)

        // It was for that slice: the next one asks again.
        model.startSlice()
        await model.waitForSlice()
        #expect(model.memoryWarning == slicer.memoryWarning)
    }

    @Test("A slice that goes on after the warning and runs out says so")
    func runsOutAnyway() async throws {
        let store = KeptPlatesTests.store()
        defer { try? FileManager.default.removeItem(at: store.folder) }
        var slicer = Self.orca
        slicer.memoryWarning = MemoryWarning(needed: 3_000_000_000, available: 1_000_000_000)
        slicer.failure = (1, SlicingSession.Error.insufficientMemory(estimated: 3_000_000_000, available: 1_000_000_000))
        let model = await Self.plate(slicers: [slicer])
        try await model.sliceAnyway(keepingIn: store)
        await model.waitForSlice()
        guard case .failed(let message, _) = model.slice else {
            Issue.record("not stopped: \(model.slice)")
            return
        }
        #expect(message == "There isn’t enough memory to slice this plate.")
        #expect(model.editor.plate.objects.count == 1)
    }

    @Test("A long estimate can be left at once, and the plate sliced again")
    func leavingTheEstimate() async {
        let model = await Self.plate(slicers: [FakeSlicer(id: "orcaslicer", name: "OrcaSlicer", profiles: SlicingTests.orcaLike, endlessObjectCount: 1)])
        model.startSlice()
        #expect(model.isSlicing)
        model.cancelSlice()
        #expect(model.slice == .idle)
        model.addTestCube()
        model.startSlice()
        await model.waitForSlice()
        #expect(model.hasGCode)
    }
}
