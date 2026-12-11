// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Testing
import ModelViewer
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
        let model = WorkspaceModel(title: "Test", slicer: StandInSlicer(stageDelay: .zero))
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

    @Test func standInSliceFinishesAndGoesStale() async {
        let model = WorkspaceModel(title: "Test", slicer: StandInSlicer(stageDelay: .zero))
        model.addTestCube()
        model.startSlice()
        await model.waitForSlice()
        guard case .done(let summary) = model.slice else { Issue.record("not sliced: \(model.slice)"); return }
        #expect(summary.slicer == model.slicer.name)
        #expect(summary.layers == 100)  // 20 mm at 0.20 mm
        #expect(!summary.warnings.isEmpty)  // the stand-in always says it's a stand-in
        #expect(!model.resultIsStale)
        #expect(model.editor.selection != nil)  // a new model arrives selected
        model.editor.nudge(dx: 5, dy: 0)
        #expect(model.resultIsStale)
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
        let model = WorkspaceModel(title: "Test")
        await model.importFiles([url, url.deletingPathExtension().appendingPathExtension("step")])
        #expect(model.editor.plate.objects.count == 1)
        #expect(model.importError != nil)  // the .step file is reported, the STL still lands
    }
}
