// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Testing
import ModelViewer
@testable import Forge

/// Slices with the real engines (through SlicerKit) on the simulator: the 20 mm cube on the
/// Ender-3 Pro with the standard process and PLA, and on a CORE One. Slicing correctness is
/// SlicerKit's to test; this checks the app's adapter end to end.
@Suite("Engine smoke test", .timeLimit(.minutes(5))) @MainActor struct EngineSmokeTests {
    @Test("The 20 mm cube, with each slicer", arguments: SlicerEngines.all.map(\.id))
    func slicesTheTwentyMillimeterCube(_ slicer: String) async throws {
        let engine = try #require(SlicerEngines.all.first { $0.id == slicer })
        let model = WorkspaceModel.test(slicer: engine, checker: SlicerEngines.checker)
        await model.loadProfiles()
        #expect(model.profilesState == .loaded, "\(model.profilesState)")
        #expect(try #require(model.printerProfile).name.contains("Ender-3 Pro"))
        model.addTestCube()
        model.startSlice()
        await model.waitForSlice()

        guard case .done(let result) = model.slice else {
            Issue.record("not sliced: \(model.slice)")
            return
        }
        // Each slicer has its own standard process: 0.2 mm layers with one, 0.16 mm with the other.
        await model.loadProcessValues()
        let expected = 20 / (try #require(model.processValues?.layerHeight))
        #expect(abs(Double(result.layers) - expected) <= expected / 10)
        #expect(result.duration > 60)
        #expect(result.filamentGrams > 0.5)
        let gcode = try #require(result.gcode)
        #expect(FileManager.default.fileExists(atPath: gcode.path))
        let provenance = try #require(result.provenance)
        #expect(provenance.engineID == slicer)
        #expect(result.slicer == engine.name)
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
        #expect(Double(document.layers.count) >= expected * 0.9)
    }

    /// The app can't send to a CORE One yet, so its G-code has to be there to save or share.
    @Test("A saved CORE One slices with PrusaSlicer, passes the G-code check, and gives a file to share")
    func coreOne() async throws {
        let record = SlicingTests.record(model: "CORE One", nozzle: 0.4, material: "PLA")
        let model = WorkspaceModel(title: "Core", slicers: SlicerEngines.all, printer: record, printers: PrinterLibrary(records: [record]),
                                   defaultMaterial: nil, checker: SlicerEngines.checker, activity: SliceActivity(isEnabled: false))
        await model.loadProfiles()
        #expect(model.slicerChoices.map(\.id).contains("prusaslicer"))
        model.chooseSlicer("prusaslicer")
        #expect(model.slicer.id == "prusaslicer")
        // The standard and the high-flow 0.4 mm nozzle: only the person knows which.
        #expect(model.openQuestion == .machine)
        model.picks.printer = try #require(model.printerSuggestions.first { $0.name.contains("0.4") && !$0.name.contains("HF") }).id
        if model.picks.process == nil { model.picks.process = model.processChoices.first?.id }
        if model.picks.filament == nil { model.picks.filament = model.filamentChoices.first { $0.material == "PLA" }?.id }
        model.addTestCube()
        model.startSlice()
        await model.waitForSlice()
        guard case .done(let result) = model.slice else {
            Issue.record("not sliced: \(model.slice)")
            return
        }
        #expect(result.slicer == "PrusaSlicer")
        let check = try #require(model.check)
        #expect(check.isPassing, "\(check.findings.filter { $0.severity == .failure })")
        #expect(FileManager.default.fileExists(atPath: try #require(model.result?.gcode).path))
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
