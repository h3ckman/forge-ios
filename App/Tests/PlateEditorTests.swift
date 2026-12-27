// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import GCodeKit
import Testing
import ModelViewer
import PrinterKit
@testable import Forge

@Suite("Plate editor") @MainActor struct PlateEditorTests {
    private let printer = PrinterRecord(name: "Workshop", connection: .init(connector: .moonraker, address: "192.0.2.10"),
                                        machine: PrinterKit.MachineDefinition(model: "Ender-3 Pro"))

    // MARK: The slice button

    @Test func slicesOnceThereIsSomethingThatFits() async {
        let model = WorkspaceModel.test()
        #expect(PlateSliceButtonView.phase(for: model) == .slice(enabled: false))
        await model.loadProfiles()
        model.addTestCube()
        #expect(PlateSliceButtonView.phase(for: model) == .slice(enabled: true))
        model.editor.setSize(model.editor.plate.objects[0].id, [400, 400, 400], uniform: true)
        #expect(PlateSliceButtonView.phase(for: model) == .slice(enabled: false))
    }

    @Test func showsProgressWhileSlicing() async {
        let model = WorkspaceModel.test(slicer: StandInSlicer(stageDelay: .seconds(60)))
        await model.loadProfiles()
        model.addTestCube()
        model.startSlice()
        guard case .slicing = PlateSliceButtonView.phase(for: model) else {
            Issue.record("not slicing: \(PlateSliceButtonView.phase(for: model))")
            return
        }
        model.cancelSlice()
        #expect(PlateSliceButtonView.phase(for: model) == .slice(enabled: true))
    }

    @Test func printsACurrentSliceWithItsPrinter() async {
        let model = WorkspaceModel.test(slicer: FakeSlicer(profiles: StandInSlicer.catalog), printer: printer)
        await sliced(model)
        #expect(PlateSliceButtonView.phase(for: model) == .print)
    }

    @Test func exportsWithNoPrinter() async {
        let model = WorkspaceModel.test(slicer: FakeSlicer(profiles: StandInSlicer.catalog))
        await sliced(model)
        #expect(PlateSliceButtonView.phase(for: model) == .export)
    }

    @Test func slicesAgainAfterAnEdit() async {
        let model = WorkspaceModel.test(slicer: FakeSlicer(profiles: StandInSlicer.catalog), printer: printer)
        await sliced(model)
        model.editor.nudge(dx: 5, dy: 0)
        #expect(PlateSliceButtonView.phase(for: model) == .stale)
    }

    // MARK: The subtitle

    @Test func subtitleCountsTheObjectsAndThePrinterTheyFit() async {
        let model = WorkspaceModel.test()
        #expect(PlateEditorView.subtitleWords(for: model) == model.sliceBlocker)
        await model.loadProfiles()
        model.addTestCube()
        #expect(PlateEditorView.subtitleWords(for: model) == "1 object · fits \(model.editor.plate.machine.name)")
        model.addTestCube()
        #expect(PlateEditorView.subtitleWords(for: model) == "2 objects · fits \(model.editor.plate.machine.name)")
    }

    @Test func subtitleNamesObjectsOutsideTheBuildVolume() async {
        let model = WorkspaceModel.test()
        await model.loadProfiles()
        model.addTestCube()
        model.editor.setSize(model.editor.plate.objects[0].id, [400, 400, 400], uniform: true)
        #expect(PlateEditorView.objectsOutside(model) == 1)
        #expect(PlateEditorView.subtitleWords(for: model) == "1 object outside the build volume")
    }

    @Test func subtitleFollowsTheSlice() async {
        let model = WorkspaceModel.test(slicer: StandInSlicer(stageDelay: .seconds(60)))
        await model.loadProfiles()
        model.addTestCube()
        model.startSlice()
        #expect(PlateEditorView.subtitleWords(for: model) == "Slicing 0%")
        model.cancelSlice()

        let done = WorkspaceModel.test()
        await sliced(done)
        #expect(PlateEditorView.subtitleWords(for: done).hasPrefix("Sliced · "))
    }

    // MARK: Closing

    @Test func asksBeforeClosingOnlyWithUnsavedChanges() {
        let model = WorkspaceModel.test()
        #expect(!PlateClosePrompt.asks(beforeClosing: model))
        model.addTestCube()
        #expect(PlateClosePrompt.asks(beforeClosing: model))
        model.markClean()
        #expect(!PlateClosePrompt.asks(beforeClosing: model))
    }

    // MARK: G-code

    @Test func scrubberTicksTheLayersWhereTheToolChanges() async {
        var lines = ["G28", "G90", "M83"]
        for layer in 1...4 {
            lines.append(";LAYER_CHANGE")
            lines.append("G1 Z\(Double(layer) * 0.2) F600")
            if layer == 3 { lines.append("T1") }
            lines += ["G1 X10 Y10 F3000", "G1 X30 Y10 E1 F1200", "G1 X30 Y30 E1"]
        }
        let document = GCodeDocument(string: lines.joined(separator: "\n"))
        #expect(await GCodeLayerControlsView.toolChanges(in: document) == [3])
    }

    private func sliced(_ model: WorkspaceModel) async {
        await model.loadProfiles()
        model.addTestCube()
        model.startSlice()
        await model.waitForSlice()
    }
}
