// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Testing
import ModelViewer
import PrinterKit
@testable import Forge

@Suite("Workspace") @MainActor struct WorkspaceTests {
    @Test(arguments: [
        (CGSize(width: 393, height: 852), WorkspaceArrangement.sheet),               // iPhone portrait
        (CGSize(width: 852, height: 393), .sidePanel),                               // iPhone landscape (compact height)
        (CGSize(width: 507, height: 1024), .sheet),                                  // narrow iPad window
        (CGSize(width: 744, height: 1133), .split(navigatorShown: false)),           // iPad mini portrait (medium)
        (CGSize(width: 1180, height: 820), .split(navigatorShown: true)),            // 11-inch landscape (expanded)
        (CGSize(width: 1366, height: 1024), .split(navigatorShown: true)),           // 13-inch landscape (large)
    ])
    func arrangementFollowsTheWindow(size: CGSize, expected: WorkspaceArrangement) {
        #expect(WorkspaceArrangement(size: size) == expected)
    }

    @Test func sliceNeedsModelsThatFit() async {
        let model = WorkspaceModel.test()
        await model.loadProfiles()
        #expect(!model.canSlice)
        #expect(model.sliceBlocker != nil)
        model.addTestCube()
        #expect(model.canSlice)
        let id = model.editor.plate.objects[0].id
        model.editor.setSize(id, [300, 300, 300], uniform: true)
        #expect(!model.canSlice)
        model.editor.undo()
        #expect(model.canSlice)
    }

    @Test func sliceWaitsForProfiles() async {
        let model = WorkspaceModel.test()
        model.addTestCube()
        #expect(!model.canSlice)
        await model.loadProfiles()
        #expect(model.canSlice)
    }

    @Test func standInSliceFinishesAndGoesStale() async {
        let model = WorkspaceModel.test()
        await model.loadProfiles()
        model.addTestCube()
        model.startSlice()
        await model.waitForSlice()
        guard case .done(let summary) = model.slice else { Issue.record("not sliced: \(model.slice)"); return }
        #expect(summary.slicer == model.slicer.name)
        #expect(summary.layers == 100)  // 20 mm at 0.20 mm
        #expect(!summary.warnings.isEmpty)  // the stand-in always says it's a stand-in
        #expect(!model.hasGCode)  // nothing to preview or print
        #expect(model.printBlocker != nil)
        #expect(!model.resultIsStale)
        #expect(model.editor.selection != nil)  // a new model arrives selected
        model.editor.nudge(dx: 5, dy: 0)
        #expect(model.resultIsStale)
    }

    @Test func inspectorPagesFollowTheSelection() {
        let model = WorkspaceModel.test()
        model.addTestCube()
        model.addTestCube()
        let a = model.editor.plate.objects[0].id, b = model.editor.plate.objects[1].id
        model.inspectorPath = [.object(a)]
        #expect(model.editor.selection == a)  // opening an object's page selects it
        model.editor.selection = b
        model.followSelection(b)
        #expect(model.inspectorPath == [.object(b)])
        model.followSelection(nil)
        #expect(model.inspectorPath.isEmpty)
        model.inspectorPath = [.process]
        model.followSelection(a)
        #expect(model.inspectorPath == [.process])  // other pages stay put
        model.show(.handOff)
        #expect(model.inspectorPath == [.handOff])
    }

    @Test func processValuesShowBesideTheSettings() async {
        let model = WorkspaceModel.test()
        await model.loadProcessValues()
        #expect(model.processValues == nil)  // nothing before the profiles load
        await model.loadProfiles()
        await model.loadProcessValues()
        #expect(model.processValues?.layerHeight != nil)
    }

    @Test func importsAnSTLFromFiles() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("tri-\(UUID().uuidString).stl")
        let stl = """
        solid t
        facet normal 0 0 1
        outer loop
        vertex 0 0 0
        vertex 30 0 0
        vertex 0 30 5
        endloop
        endfacet
        endsolid t
        """
        try Data(stl.utf8).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        let model = WorkspaceModel.test()
        await model.importFiles([url, url.deletingPathExtension().appendingPathExtension("step")])
        #expect(model.editor.plate.objects.count == 1)
        #expect(model.importError != nil)  // the .step file is reported, the STL still lands
    }
}

extension WorkspaceModel {
    /// A Workspace with the stand-in slicer, no background task, no G-code check, and none of
    /// the app's saved printers.
    static func test(title: String = "Test", slicer: any PlateSlicing = StandInSlicer(stageDelay: .zero), printer: PrinterRecord? = nil,
                     printers: PrinterLibrary = PrinterLibrary(records: []), defaultMaterial: String? = nil,
                     destination: SliceDestination? = nil, checker: (any GCodeChecking)? = nil) -> WorkspaceModel {
        WorkspaceModel(title: title, slicers: [slicer], printer: printer, printers: printers, defaultMaterial: defaultMaterial,
                       destination: destination, checker: checker,
                       activity: SliceActivity(isEnabled: false))
    }
}

extension KeptPlates {
    /// `restore(_:printers:slicers:activity:)` with one slicer.
    func restore(_ plate: KeptPlate, printers: PrinterLibrary, slicer: any PlateSlicing, activity: SliceActivity) async throws -> WorkspaceModel {
        try await restore(plate, printers: printers, slicers: [slicer], activity: activity)
    }
}
