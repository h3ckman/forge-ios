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

    // MARK: One that can't be read

    /// Both slicers, the one with this id unreadable.
    static func slicers(unreadable id: String) -> [any PlateSlicing] {
        [orca, prusa].map { slicer in
            var slicer = slicer
            if slicer.id == id { slicer.profilesError = CocoaError(.fileReadCorruptFile) }
            return slicer
        }
    }

    @Test("A slicer that can't be read is named, and the other one slices the plate", arguments: [
        ("prusaslicer", "orcaslicer", "PrusaSlicer's settings couldn't be read."),
        ("orcaslicer", "prusaslicer", "OrcaSlicer's settings couldn't be read."),
    ])
    func unreadable(id: String, other: String, message: String) async {
        let model = await Self.plate(for: SlicingTests.record(model: "Ender-3 Pro"), slicers: Self.slicers(unreadable: id))
        #expect(model.profilesState == .loaded)
        #expect(model.slicer.id == other)
        #expect(model.canSlice)
        #expect(model.slicerChoices.map(\.id) == [other])
        #expect(model.unreadableSlicers.map(\.message) == [message])
        #expect(!model.isMissingItsSlicer)
    }

    @Test("Nothing is named when both can be read")
    func bothReadable() async {
        #expect(await Self.plate().unreadableSlicers.isEmpty)
    }

    @Test("A printer the other slicer doesn't know gets the same message, not a question about the printer", arguments: [
        ("prusaslicer", "CORE One", "PrusaSlicer's settings couldn't be read."),
        ("orcaslicer", "Creality K1", "OrcaSlicer's settings couldn't be read."),
    ])
    func unreadableAndUnknown(id: String, printer: String, message: String) async throws {
        let record = SlicingTests.record(model: printer)
        let library = PrinterLibrary(records: [record])
        let model = await Self.plate(for: record, in: library, slicers: Self.slicers(unreadable: id))
        #expect(model.openQuestion == .machine)
        #expect(model.isMissingItsSlicer)
        #expect(model.question == message)

        // Another printer can stand in for this plate; it doesn't say what the saved one is.
        model.picks.printer = try #require(model.profiles.printers.first).id
        #expect(model.canSlice)
        #expect(!model.isMissingItsSlicer)
        #expect(library.records == [record])
    }

    @Test("Neither can be read: the plate says why, and both are named for a report")
    func neitherReadable() async {
        var (first, second) = (Self.orca, Self.prusa)
        first.profilesError = CocoaError(.fileReadCorruptFile)
        second.profilesError = CocoaError(.fileReadCorruptFile)
        let model = await Self.plate(slicers: [first, second])
        guard case .failed = model.profilesState else {
            Issue.record("not failed: \(model.profilesState)")
            return
        }
        #expect(!model.canSlice)
        #expect(model.unreadableSlicers.map(\.id) == ["orcaslicer", "prusaslicer"])
    }

    @Test("A kept plate whose slicer can't be read slices with the other, and stays kept with its own until the person chooses")
    func unreadableAndKept() async throws {
        let store = KeptPlatesTests.store()
        defer { try? FileManager.default.removeItem(at: store.folder) }
        let record = SlicingTests.record(model: "Ender-3 Pro")
        let model = await Self.plate(for: record)
        model.chooseSlicer("prusaslicer")
        let picks = model.picks
        try await store.keep(model)

        let kept = try #require(store.plates.first)
        let reopened = try await store.restore(kept, printers: PrinterLibrary(records: [record]), slicers: Self.slicers(unreadable: "prusaslicer"),
                                                activity: SliceActivity(isEnabled: false))
        await reopened.loadProfiles()
        #expect(reopened.slicer.id == "orcaslicer")
        #expect(reopened.canSlice)
        #expect(reopened.unreadableSlicers.map(\.id) == ["prusaslicer"])
        #expect(!reopened.hasUnsavedChanges)
        #expect(reopened.slicerToKeep == "prusaslicer")
        #expect(reopened.picksToKeep == picks)

        reopened.picks.process = try #require(reopened.processChoices.last { $0.id != reopened.picks.process }).id
        #expect(reopened.slicerToKeep == "orcaslicer")
        #expect(reopened.picksToKeep == reopened.picks)
    }

    static let k1 = "Creality K1 (0.4 nozzle)"
    static let otherNozzle = "Creality Ender-3 Pro 0.6 nozzle"

    @Test("A kept plate whose slicer can't be read asks for a printer, unless it's for the saved one", arguments: [
        nil, SlicingTests.record(model: "Ender-3 Pro"),
    ] as [PrinterRecord?])
    func unreadableAndKeptForAnotherPrinter(record: PrinterRecord?) async throws {
        let store = KeptPlatesTests.store()
        defer { try? FileManager.default.removeItem(at: store.folder) }
        let library = PrinterLibrary(records: [record].compactMap(\.self))
        let model = await Self.plate(for: record, in: library)
        model.picks.printer = Self.k1
        let kept = try await store.keep(model)

        let reopened = try await store.restore(kept, printers: library, slicers: Self.slicers(unreadable: "orcaslicer"),
                                               activity: SliceActivity(isEnabled: false))
        await reopened.loadProfiles()
        #expect(reopened.slicer.id == "prusaslicer")
        #expect(reopened.openQuestion == .machine)
        #expect(!reopened.canSlice)
        #expect(reopened.question == "OrcaSlicer's settings couldn't be read.")
        #expect(!reopened.hasUnsavedChanges)
        #expect(reopened.slicerToKeep == "orcaslicer")
        #expect(reopened.picksToKeep == kept.profiles)

        reopened.picks.printer = "Prusa MINI 0.4"
        #expect(reopened.slicerToKeep == "prusaslicer")
        #expect(library.records == [record].compactMap(\.self), "the choice is for this plate only")
    }

    @Test("Once the kept plate's own slicer can be read again, going back to it gives the plate as it was kept")
    func readableAgain() async throws {
        let store = KeptPlatesTests.store()
        defer { try? FileManager.default.removeItem(at: store.folder) }
        let model = await Self.plate()
        model.picks.printer = Self.k1
        model.picks.process = "0.12mm Fine @Creality Ender3 Pro"
        let kept = try await store.keep(model)

        let isUnreadable = Mutex(true)
        var orca = Self.orca
        orca.isUnreadable = { isUnreadable.withLock(\.self) }
        let reopened = try await store.restore(kept, printers: PrinterLibrary(records: []), slicers: [orca, Self.prusa],
                                               activity: SliceActivity(isEnabled: false))
        await reopened.loadProfiles()
        #expect(reopened.openQuestion == .machine)
        isUnreadable.withLock { $0 = false }
        await reopened.loadProfiles()
        #expect(reopened.unreadableSlicers.isEmpty)
        #expect(reopened.slicerChoices.map(\.id) == ["orcaslicer", "prusaslicer"])
        reopened.chooseSlicer("orcaslicer")
        #expect(reopened.picks == model.picks)
        #expect(!reopened.hasUnsavedChanges)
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

    // MARK: The plate's own printer

    @Test("The plate's own printer decides which slicers are offered, not the saved one", arguments: [
        nil, SlicingTests.record(model: "Ender-3 Pro"),
    ] as [PrinterRecord?])
    func offeredForThePlatesPrinter(record: PrinterRecord?) async {
        let model = await Self.plate(for: record)
        #expect(model.slicerChoices.map(\.id) == ["orcaslicer", "prusaslicer"])
        model.picks.printer = Self.k1
        #expect(model.slicerChoices.map(\.id) == ["orcaslicer"], "PrusaSlicer has no K1")
        model.picks.printer = Self.otherNozzle
        #expect(model.slicerChoices.map(\.id) == ["orcaslicer", "prusaslicer"])
    }

    @Test("A plate that isn't for the saved printer asks without naming it")
    func asksWithoutTheSavedPrinter() async {
        let record = SlicingTests.record(model: "Ender-3 Pro")
        let library = PrinterLibrary(records: [record])
        let model = await Self.plate(for: record, in: library)
        model.picks.printer = Self.otherNozzle
        model.chooseSlicer("prusaslicer")
        #expect(model.openQuestion == .machine)
        #expect(model.question == "Choose a printer.")
        #expect(model.printerSuggestions.isEmpty)
        model.picks.printer = "Ender-3 Pro"
        #expect(model.canSlice)
        #expect(library.records == [record])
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

    @Test("A plate kept while it asks reopens as it was before the switch", arguments: [
        (nil, "Creality Ender-3 Pro 0.6 nozzle"),
        (SlicingTests.record(model: "CORE One", profile: "Creality CR-10 0.4 nozzle"), "cr10-0.4"),
    ] as [(PrinterRecord?, String)])
    func keptWhileAsking(record: PrinterRecord?, printer: String) async throws {
        let store = KeptPlatesTests.store()
        defer { try? FileManager.default.removeItem(at: store.folder) }
        let model = await Self.plate(for: record)
        model.picks.printer = printer
        model.picks.process = "0.12mm Fine @Creality Ender3 Pro"
        let before = model.picks
        model.chooseSlicer("prusaslicer")
        #expect(model.openQuestion == .machine)
        let kept = try await store.keep(model)

        let reopened = try await store.restore(kept, printers: PrinterLibrary(records: [record].compactMap(\.self)),
                                               slicers: [Self.orca, Self.prusa], activity: SliceActivity(isEnabled: false))
        await reopened.loadProfiles()
        #expect(reopened.slicer.id == "orcaslicer")
        #expect(reopened.picks == before)
        #expect(reopened.canSlice)
    }

    enum Edit: CaseIterable {
        case move, settings, slicer

        @MainActor func apply(to model: WorkspaceModel) {
            switch self {
            case .move:
                let cube = model.editor.plate.objects[0]
                var transform = cube.transform
                transform.position += [30, 20, 0]
                model.editor.setTransform(cube.id, transform)
            case .settings: model.settings.infillDensity = 55
            case .slicer: model.chooseSlicer("prusaslicer")
            }
        }
    }

    @Test("A change made while the plate is being saved is still unsaved", arguments: Edit.allCases)
    func editedWhileKeeping(_ edit: Edit) async throws {
        let store = KeptPlatesTests.store()
        defer { try? FileManager.default.removeItem(at: store.folder) }
        let model = await Self.plate()
        let keeping = Task { try await store.keep(model) }
        await Task.yield()
        edit.apply(to: model)
        _ = try await keeping.value
        #expect(model.hasUnsavedChanges)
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

    @Test("Slicing anyway slices the plate, the settings and the slicer that were saved", arguments: Edit.allCases)
    func editedWhileSaving(_ edit: Edit) async throws {
        let store = KeptPlatesTests.store()
        defer { try? FileManager.default.removeItem(at: store.folder) }
        let sliced = Mutex<SliceRequest?>(nil)
        var slicers = [Self.orca, Self.prusa]
        for index in slicers.indices { slicers[index].onSlice = { request in sliced.withLock { $0 = request } } }
        let model = await Self.plate(slicers: slicers)
        let (plate, settings) = (model.editor.plate, model.settings)
        let saving = Task { try await model.sliceAnyway(keepingIn: store) }
        await Task.yield()
        edit.apply(to: model)
        try await saving.value
        await model.waitForSlice()

        let last = sliced.withLock(\.self)
        let request = try #require(last)
        #expect(request.plate.objects.map(\.transform) == plate.objects.map(\.transform))
        #expect(request.settings == settings)
        #expect(model.result?.slicer == "OrcaSlicer")
        #expect(store.plates.first?.slicer == "orcaslicer")
        // Slicing holds the slicer, so only the other two change the plate.
        #expect(model.hasUnsavedChanges == (edit != .slicer))
        #expect(model.resultIsStale == (edit != .slicer))
    }

    @Test("Canceled while the plate is being saved, it isn't sliced")
    func canceledWhileSaving() async throws {
        let store = KeptPlatesTests.store()
        defer { try? FileManager.default.removeItem(at: store.folder) }
        let model = await Self.plate()
        let saving = Task { try await model.sliceAnyway(keepingIn: store) }
        await Task.yield()
        #expect(model.isSlicing)
        model.cancelSlice()
        try await saving.value
        await model.waitForSlice()
        #expect(model.slice == .idle)
        #expect(store.plates.count == 1)
    }

    enum LateEnd: CaseIterable { case warning, failure, cancellation, result }

    @Test("What a canceled slice still says is ignored, and leaves a newer slice alone", arguments: LateEnd.allCases)
    func endsAfterCancel(_ end: LateEnd) async throws {
        var orca = Self.orca
        switch end {
        case .warning: orca.memoryWarning = MemoryWarning(needed: 2, available: 1)
        case .failure: orca.failure = (1, CocoaError(.fileReadUnknown))
        case .cancellation: orca.failure = (1, CancellationError())
        case .result: break
        }
        var prusa = Self.prusa
        prusa.endlessObjectCount = 1
        let model = await Self.plate(slicers: [orca, prusa])
        model.startSlice()
        model.cancelSlice()
        model.chooseSlicer("prusaslicer")
        model.startSlice()
        try await Task.sleep(for: .milliseconds(200))
        #expect(model.memoryWarning == nil)
        #expect(model.isSlicing)
        model.cancelSlice()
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
