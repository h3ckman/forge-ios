// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ModelViewer
import PrinterKit
import Testing
@testable import Forge

/// The plate's bed is the bed of the printer it slices for (h3ckman/forge-ios#488).
@Suite("The plate's bed") @MainActor struct PlateBedTests {
    static let ender3Pro = "Creality Ender-3 Pro 0.4 nozzle"
    static let ender2Pro = "Creality Ender-2 Pro 0.4 nozzle"
    static let cr10 = "Creality CR-10 0.4 nozzle"

    private static func plate(for printer: PrinterRecord? = nil) async -> WorkspaceModel {
        let model = WorkspaceModel.test(slicer: FakeSlicer(profiles: SlicingTests.orcaLike), printer: printer)
        await model.loadProfiles()
        return model
    }

    /// Adds a 20 mm cube `offset` from the bed's middle.
    private static func addCube(_ name: String, at offset: SIMD2<Double>, to model: WorkspaceModel) throws -> UUID {
        let id = try #require(model.editor.add([ImportedObject(name: name, mesh: .box(size: [20, 20, 20]))]).first)
        var transform = try #require(model.editor.plate[id]).transform
        let middle = model.editor.plate.machine.bedCenter
        transform.position = [middle.x + offset.x, middle.y + offset.y, 10]
        model.editor.setTransform(id, transform)
        return id
    }

    private static func offset(of id: UUID, in model: WorkspaceModel) throws -> SIMD2<Double> {
        let position = try #require(model.editor.plate[id]).transform.position
        let middle = model.editor.plate.machine.bedCenter
        return [position.x - middle.x, position.y - middle.y]
    }

    // MARK: Which bed

    @Test("The bed is the slicer's for the printer, not the size the printer reported")
    func bedOfTheProfile() async {
        let model = await Self.plate(for: SlicingTests.record(model: "Ender-3 Pro", volume: BuildVolume(x: 235, y: 235, z: 250)))
        #expect(model.editor.plate.machine.volume.max == [220, 220, 250])
    }

    @Test("Without a saved printer it's the Ender-3 Pro's, before and after the slicer's printers load")
    func bedWithoutAPrinter() async {
        let model = WorkspaceModel.test(slicer: FakeSlicer(profiles: SlicingTests.orcaLike))
        #expect(model.editor.plate.machine.volume.max == [220, 220, 250])
        await model.loadProfiles()
        #expect(model.editor.plate.machine.volume.max == [220, 220, 250])
    }

    @Test("Choosing another printer changes the bed and the height")
    func bedFollowsTheChoice() async {
        let model = await Self.plate()
        model.selection?.printer = Self.cr10
        #expect(model.editor.plate.machine.volume.max == [300, 300, 400])
        model.selection?.printer = Self.ender2Pro
        #expect(model.editor.plate.machine.volume.max == [165, 165, 180])
    }

    // MARK: The parts on it

    @Test("Parts keep their place from the bed's middle when the bed changes")
    func partsKeepTheirPlace() async throws {
        let model = await Self.plate()
        let middle = try Self.addCube("Middle", at: .zero, to: model)
        let aside = try Self.addCube("Aside", at: [-40, 25], to: model)
        model.selection?.printer = Self.cr10
        #expect(model.editor.plate.machine.bedCenter == [150, 150, 0])
        #expect(try Self.offset(of: middle, in: model) == .zero)
        #expect(try Self.offset(of: aside, in: model) == [-40, 25])
    }

    @Test("The plate says which parts no longer fit the new bed")
    func namesThePartsThatNoLongerFit() async throws {
        let model = await Self.plate()
        _ = try Self.addCube("Hook", at: .zero, to: model)
        _ = try Self.addCube("Bracket", at: [-95, 0], to: model)
        #expect(PlateEditorView.fitWarning(for: model) == nil)
        model.selection?.printer = Self.ender2Pro
        #expect(PlateEditorView.fitWarning(for: model) == "Bracket is outside the build volume")
        #expect(!model.canSlice)
        _ = try Self.addCube("Lid", at: [95, 0], to: model)
        #expect(PlateEditorView.fitWarning(for: model) == "Bracket and Lid are outside the build volume")
        model.selection?.printer = Self.cr10
        #expect(PlateEditorView.fitWarning(for: model) == nil)
        #expect(model.canSlice)
    }

    @Test("Undo after the bed changed takes back the edit, not the bed")
    func undoKeepsTheBed() async throws {
        let model = await Self.plate()
        let cube = try Self.addCube("Cube", at: .zero, to: model)
        model.editor.nudge(dx: 30, dy: 0)
        model.selection?.printer = Self.cr10
        model.editor.undo()
        #expect(model.editor.plate.machine.volume.max == [300, 300, 400])
        #expect(try Self.offset(of: cube, in: model) == .zero)
        model.editor.redo()
        #expect(model.editor.plate.machine.volume.max == [300, 300, 400])
        #expect(try Self.offset(of: cube, in: model) == [30, 0])
    }

    @Test("A slice still counts after trying another printer and going back")
    func goingBackKeepsTheSlice() async throws {
        let model = await Self.plate()
        _ = try Self.addCube("Cube", at: [-40, 25], to: model)
        model.startSlice()
        await model.waitForSlice()
        #expect(!model.resultIsStale)
        model.selection?.printer = Self.cr10
        #expect(model.editor.plate.machine.volume.max == [300, 300, 400])
        #expect(model.resultIsStale)
        model.selection?.printer = Self.ender3Pro
        #expect(!model.resultIsStale)
    }

    @Test("A kept plate saved with another bed opens on its printer's, its parts where they were from the middle")
    func keptPlateMovesToItsPrintersBed() async throws {
        let store = KeptPlatesTests.store()
        defer { try? FileManager.default.removeItem(at: store.folder) }
        let model = await Self.plate()
        let cube = try Self.addCube("Cube", at: [-40, 25], to: model)
        var kept = try await store.keep(model)
        // As the app kept plates before: on a bed of 235 × 235 mm, whatever the printer.
        kept.machine = ModelViewer.MachineDefinition(name: "Ender 3 Pro", bedSize: [235, 235], maxHeight: 250)
        kept.objects[0].position = [117.5 - 40, 117.5 + 25, 10]

        let restored = try await store.restore(kept, printers: [], slicer: FakeSlicer(profiles: SlicingTests.orcaLike),
                                               activity: SliceActivity(isEnabled: false))
        await restored.loadProfiles()
        #expect(restored.editor.plate.machine.volume.max == [220, 220, 250])
        #expect(try Self.offset(of: cube, in: restored) == [-40, 25])
        #expect(!restored.hasUnsavedChanges, "the bed moved, not the person")
    }

    // MARK: A printer smaller than its profile

    @Test("A printer whose own bed is smaller than the plate's is named with its size", arguments: [
        (BuildVolume(x: 200, y: 210, z: 250), nil, BuildVolume(x: 200, y: 210, z: 250)),
        (BuildVolume(x: 235, y: 235, z: 250), nil, nil),
        (BuildVolume(x: 220, y: 220, z: 250), nil, nil),
        // What a live connection reports counts too, and the smaller one wins.
        (nil, BuildVolume(x: 200, y: 200, z: 250), BuildVolume(x: 200, y: 200, z: 250)),
        (BuildVolume(x: 235, y: 235, z: 250), BuildVolume(x: 200, y: 235, z: 200), BuildVolume(x: 200, y: 220, z: 200)),
        // Sides that aren't set in the printer's settings are zero.
        (BuildVolume(x: 200, y: 0, z: 0), nil, BuildVolume(x: 200, y: 220, z: 250)),
        (nil, nil, nil),
    ] as [(BuildVolume?, BuildVolume?, BuildVolume?)])
    func smallerPrinter(saved: BuildVolume?, reported: BuildVolume?, expected: BuildVolume?) async {
        let model = await Self.plate(for: SlicingTests.record(model: "Ender-3 Pro", volume: saved))
        #expect(model.smallerVolume(reported: reported) == expected)
        model.addTestCube()
        #expect(model.canSlice, "it's a warning: the bed stays the profile's")
    }
}
