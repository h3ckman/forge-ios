// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Testing
import ModelViewer
@testable import Forge

/// One slice with the real engine (OrcaSlicer, through SlicerKit) on the simulator: the
/// 20 mm cube on the Ender-3 Pro with the standard process and PLA. Slicing correctness is
/// SlicerKit's to test; this checks the app's adapter end to end.
@Suite("Engine smoke test", .timeLimit(.minutes(5))) @MainActor struct EngineSmokeTests {
    @Test func slicesTheTwentyMillimeterCube() async throws {
        let model = WorkspaceModel.test(slicer: SlicerEngines.default, checker: SlicerEngines.checker)
        await model.loadProfiles()
        #expect(model.profilesState == .loaded, "\(model.profilesState)")
        let selection = try #require(model.selection)
        #expect(selection.printer.contains("Ender-3 Pro"))
        model.addTestCube()
        model.startSlice()
        await model.waitForSlice()

        guard case .done(let result) = model.slice else {
            Issue.record("not sliced: \(model.slice)")
            return
        }
        #expect(result.layers >= 90 && result.layers <= 110)  // 20 mm at 0.2 mm
        #expect(result.duration > 60)
        #expect(result.filamentGrams > 0.5)
        let gcode = try #require(result.gcode)
        #expect(FileManager.default.fileExists(atPath: gcode.path))
        let provenance = try #require(result.provenance)
        #expect(provenance.engineID == "orcaslicer")
        #expect(provenance.settingsHash?.count == 64)
        #expect(FileManager.default.fileExists(atPath: gcode.deletingLastPathComponent().appendingPathComponent("slice.json").path))

        let check = try #require(model.check)  // GCodeGuard ran on the result
        #expect(check.isPassing, "\(check.findings.filter { $0.severity == .failure })")
        #expect(model.printBlocker == nil)

        await model.loadPreview()
        guard case .loaded(let document) = model.preview else {
            Issue.record("no preview: \(model.preview)")
            return
        }
        #expect(document.layers.count >= 90)
    }

    @Test func commonSettingsChangeTheSlice() async throws {
        let model = WorkspaceModel.test(slicer: SlicerEngines.default)
        await model.loadProfiles()
        model.addTestCube()
        model.editor.duplicate(try #require(model.editor.plate.objects.first?.id))
        model.settings.layerHeight = 0.28
        model.settings.infillDensity = 40
        model.startSlice()
        await model.waitForSlice()
        guard case .done(let result) = model.slice else {
            Issue.record("not sliced: \(model.slice)")
            return
        }
        #expect(result.layers >= 65 && result.layers <= 80)  // 20 mm at 0.28 mm
        #expect(result.filamentGrams > 4)  // two cubes
        let gcode = try String(contentsOf: try #require(result.gcode), encoding: .utf8)
        // Each object labeled: Klipper's EXCLUDE_OBJECT, Marlin's M486, or Orca's comments.
        #expect(["EXCLUDE_OBJECT", "M486", "printing object"].contains { gcode.contains($0) })
    }

    /// A printer runs a line of G-code whatever wrote it, so a model's name may not make one.
    @Test("A line break in a model's name adds no line to the G-code", arguments: ["\n", "\r", "\r\n"])
    func lineBreakInANameAddsNoLine(_ lineBreak: String) async throws {
        let model = WorkspaceModel.test(slicer: SlicerEngines.default)
        await model.loadProfiles()
        model.editor.add([ImportedObject(name: "Bracket\(lineBreak)M112 ; stop", mesh: .box(size: [20, 20, 5]))])
        model.startSlice()
        await model.waitForSlice()
        guard case .done(let result) = model.slice else {
            Issue.record("not sliced: \(model.slice)")
            return
        }
        let gcode = try String(contentsOf: try #require(result.gcode), encoding: .utf8)
        #expect(gcode.contains("Bracket"), "the name isn't in the G-code, so this checks nothing")
        let added = gcode.split(whereSeparator: \.isNewline).filter { $0.drop { $0 == " " }.hasPrefix("M112") }
        #expect(added.isEmpty, "\(added.count) lines, such as \(added.first ?? "")")
    }
}
