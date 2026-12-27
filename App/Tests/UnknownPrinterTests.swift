// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import PrinterKit
import Testing
@testable import Forge

/// A plate for a printer the slicer can't tell asks, and never picks somebody else's printer
/// (h3ckman/forge-ios#481).
@Suite("A printer the slicer doesn't know") @MainActor struct UnknownPrinterTests {
    static let cr10 = "Creality CR-10 0.4 nozzle"

    private static func plate(for record: PrinterRecord?, in library: PrinterLibrary? = nil) async -> WorkspaceModel {
        let printers = library ?? PrinterLibrary(records: [record].compactMap(\.self))
        let model = WorkspaceModel.test(slicer: FakeSlicer(profiles: SlicingTests.orcaLike), printer: record, printers: printers)
        await model.loadProfiles()
        model.addTestCube()
        return model
    }

    // MARK: Asking

    @Test("It gets no printer profile: the plate asks, and Slice waits", arguments: [
        SlicingTests.record(model: "CORE One"),
        SlicingTests.record(),
        // A nozzle the slicer has no profile for, and two profiles that fit equally.
        SlicingTests.record(model: "Ender-3 Pro", nozzle: 0.8),
        SlicingTests.record(model: "Ender-3 V2"),
        // A choice the slicer no longer has.
        SlicingTests.record(model: "CORE One", profile: "Prusa CORE One 0.4 nozzle"),
    ])
    func asks(record: PrinterRecord) async {
        let model = await Self.plate(for: record)
        #expect(model.picks.printer == nil)
        #expect(model.selection == nil)
        #expect(model.openQuestion == .machine)
        #expect(model.sliceBlocker == "Choose which printer Ender is.")
        #expect(PlateEditorView.subtitleWords(for: model) == "Choose which printer Ender is.")
        #expect(PlateSliceButtonView.phase(for: model) == .choose(.machine))
        model.startSlice()
        #expect(model.slice == .idle)
    }

    @Test("A printer the slicer knows is asked nothing")
    func knownPrinter() async {
        let model = await Self.plate(for: SlicingTests.record(model: "Ender-3 Pro"))
        #expect(model.openQuestion == nil)
        #expect(PlateSliceButtonView.phase(for: model) == .slice(enabled: true))
    }

    @Test("The slicer's profiles for its model come first; with none, there's only the whole list", arguments: [
        (SlicingTests.record(model: "Ender-3 Pro", nozzle: 0.8), ["Creality Ender-3 Pro 0.4 nozzle", "Creality Ender-3 Pro 0.6 nozzle"]),
        (SlicingTests.record(model: "Ender-3 V2"), ["Creality Ender-3 V2 0.4 nozzle", "Creality Ender-3 V2 0.4 nozzle (Klipper)"]),
        (SlicingTests.record(model: "CORE One"), []),
        (SlicingTests.record(), []),
        // It's known: there's nothing to suggest.
        (SlicingTests.record(model: "Ender-3 Pro"), []),
    ] as [(PrinterRecord, [String])])
    func suggestions(record: PrinterRecord, names: [String]) async {
        let model = await Self.plate(for: record)
        #expect(model.printerSuggestions.map(\.name) == names)
    }

    @Test("Until it's chosen, the plate shows the printer's own size")
    func bedWhileAsking() async {
        let sized = await Self.plate(for: SlicingTests.record(model: "CORE One", volume: BuildVolume(x: 250, y: 220, z: 270)))
        #expect(sized.editor.plate.machine.volume.max == [250, 220, 270])
        // Half a size is no bed.
        let half = await Self.plate(for: SlicingTests.record(model: "CORE One", volume: BuildVolume(x: 250, y: 0, z: 0)))
        #expect(half.editor.plate.machine.volume.max == [220, 220, 250])
        #expect(half.editor.plate.machine.name == "CORE One")
    }

    // MARK: Keeping the choice

    @Test("The choice is kept with the printer, by name, and the next plate has it")
    func keepsTheChoice() async throws {
        let library = PrinterLibrary(records: [SlicingTests.record(model: "CORE One")])
        let model = await Self.plate(for: library.selected, in: library)
        model.picks.printer = "cr10-0.4"
        #expect(model.canSlice)
        #expect(model.editor.plate.machine.volume.max == [300, 300, 400])
        #expect(library.selected?.machine.profile == Self.cr10)
        #expect(model.printer?.machine.profile == Self.cr10)

        let next = await Self.plate(for: library.selected, in: library)
        #expect(next.picks.printer == "cr10-0.4")
        #expect(next.openQuestion == nil)

        // Another choice replaces it.
        next.picks.printer = "Creality K1 (0.4 nozzle)"
        #expect(library.selected?.machine.profile == "Creality K1 (0.4 nozzle)")
    }

    @Test("Keeping it changes nothing else of the printer")
    func keepsTheRest() async {
        let library = PrinterLibrary(records: [SlicingTests.record(model: "CORE One")])
        let model = await Self.plate(for: library.selected, in: library)
        // Its settings changed while the plate was open.
        var changed = library.records[0]
        changed.hardware.loadedMaterial = "PETG"
        library.save(changed)
        model.picks.printer = "cr10-0.4"
        #expect(library.records[0].hardware.loadedMaterial == "PETG")
        #expect(library.records[0].machine.profile == Self.cr10)
    }

    @Test("For a printer the slicer knows, another choice is for this plate only")
    func otherChoiceForAKnownPrinter() async {
        let library = PrinterLibrary(records: [SlicingTests.record(model: "Ender-3 Pro")])
        let model = await Self.plate(for: library.selected, in: library)
        model.picks.printer = "cr10-0.4"
        #expect(model.canSlice)
        #expect(library.selected?.machine.profile == nil)
    }

    @Test("A kept plate from before, with a guessed printer, asks; once chosen, it opens with the choice")
    func keptPlateWithAGuess() async throws {
        let store = KeptPlatesTests.store()
        defer { try? FileManager.default.removeItem(at: store.folder) }
        let library = PrinterLibrary(records: [SlicingTests.record(model: "CORE One")])
        var kept = try await store.keep(await Self.plate(for: library.selected, in: library))
        kept.profiles = ProfilePicks(printer: "cr10-0.4", process: "0.12mm Fine @Creality Ender3 Pro", filament: "Generic TPU @System")

        func reopened() async throws -> WorkspaceModel {
            let model = try await store.restore(kept, printers: library, slicer: FakeSlicer(profiles: SlicingTests.orcaLike),
                                                activity: SliceActivity(isEnabled: false))
            await model.loadProfiles()
            return model
        }
        let asking = try await reopened()
        #expect(asking.openQuestion == .machine)
        asking.picks.printer = "Creality K1 (0.4 nozzle)"
        // What was picked for the parts themselves stays.
        #expect(asking.selection?.process == "0.12mm Fine @Creality Ender3 Pro")
        #expect(asking.selection?.filament == "Generic TPU @System")
        let chosen = try await reopened()
        #expect(chosen.picks.printer == "Creality K1 (0.4 nozzle)")
    }

    @Test("A plate kept while it asks for a filament opens with the same printer, asking for the same material")
    func keptPlateWithAnOpenQuestion() async throws {
        let store = KeptPlatesTests.store()
        defer { try? FileManager.default.removeItem(at: store.folder) }
        let model = await Self.plate(for: nil)
        model.picks.filament = "Generic PETG @System"
        model.picks.printer = "Creality Ender-2 Pro 0.4 nozzle"
        try #require(model.openQuestion != nil)
        _ = try await store.keep(model)

        let kept = try #require(KeptPlates(folder: store.folder).plates.first)
        let reopened = try await store.restore(kept, printers: PrinterLibrary(records: []), slicer: FakeSlicer(profiles: SlicingTests.orcaLike),
                                               activity: SliceActivity(isEnabled: false))
        await reopened.loadProfiles()
        #expect(reopened.picks == model.picks)
        #expect(reopened.picks.printer == "Creality Ender-2 Pro 0.4 nozzle")
        #expect(reopened.picks.filament == nil)
        #expect(reopened.material == "PETG")
    }

    // MARK: Filaments and processes

    @Test("No filament of the wanted material: it asks, and never takes another material")
    func materialTheSlicerLacks() async {
        let model = await Self.plate(for: SlicingTests.record(model: "Ender-2 Pro", material: "PETG"))
        model.picks.process = "0.20mm Standard @Creality Ender3 Pro"
        #expect(model.picks.filament == nil)
        #expect(model.openQuestion == .filament)
        #expect(model.sliceBlocker == "Choose a filament: there's no PETG for this printer.")
        #expect(PlateSliceButtonView.phase(for: model) == .choose(.filament))
        model.picks.filament = "Generic PLA @System"
        #expect(model.canSlice)
    }

    @Test("Another printer gets the same material from its own filaments, or the plate asks")
    func materialFollowsToAnotherPrinter() async {
        let model = await Self.plate(for: nil)
        model.picks.filament = "Generic PETG @System"
        model.picks.printer = "Creality K1 (0.4 nozzle)"
        #expect(model.selection?.filament == "Generic PETG @K1")
        model.picks.printer = "Creality Ender-2 Pro 0.4 nozzle"
        #expect(model.picks.filament == nil)
        #expect(model.openQuestion == .filament)
        // Back where there is one.
        model.picks.printer = "Creality K1 (0.4 nozzle)"
        #expect(model.selection?.filament == "Generic PETG @K1")
    }

    @Test("No process to start with: it asks")
    func noProcessToStartWith() async {
        let model = await Self.plate(for: SlicingTests.record(model: "Ender-2 Pro"))
        #expect(model.picks.filament == "Generic PLA @System")
        #expect(model.openQuestion == .process)
        #expect(model.sliceBlocker == "Choose a process.")
        model.picks.process = "0.12mm Fine @Creality Ender3 Pro"
        #expect(model.canSlice)
    }

    // MARK: The demo

    @Test("The demo's printer is one the slicer knows")
    func demoPrinter() async {
        let model = await Self.plate(for: DemoMode.printerRecord)
        #expect(model.picks.printer == "Creality Ender-3 Pro 0.4 nozzle")
        #expect(DemoMode.printerRecord.machine.model == "Ender-3 Pro")
    }
}
