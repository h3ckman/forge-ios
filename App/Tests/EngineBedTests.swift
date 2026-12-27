// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import GCodeKit
import ModelViewer
import Testing
import UIKit
import simd
@testable import Forge

/// Where a part on the plate really prints, through the real engine (h3ckman/forge-ios#488).
@Suite("Beds through the engine", .timeLimit(.minutes(5))) @MainActor struct EngineBedTests {
    /// The Ender-3 Pro's bed starts at zero; the CR-6 SE's runs from 5 to 230 mm across.
    @Test("A part near a corner prints where the plate and the sliced preview show it", arguments: [
        ("Creality Ender-3 Pro 0.4 nozzle", SIMD3(220.0, 220, 250), SIMD2(0.0, 0)),
        ("Creality CR-6 SE 0.4 nozzle", SIMD3(225.0, 235, 250), SIMD2(5.0, 0)),
    ])
    func cornerPart(printer: String, bed: SIMD3<Double>, origin: SIMD2<Double>) async throws {
        let model = WorkspaceModel.test(slicer: SlicerEngines.default, checker: SlicerEngines.checker)
        await model.loadProfiles()
        model.picks.printer = try #require(model.profiles.printers.first { $0.name == printer }).id
        #expect(model.editor.plate.machine.volume.max == bed)

        let id = try #require(model.editor.add([ImportedObject(name: "Corner", mesh: .box(size: [20, 20, 5]))]).first)
        let place = SIMD3(22.0, 40, 2.5)
        model.editor.setTransform(id, ObjectTransform(position: place))
        model.startSlice()
        await model.waitForSlice()
        guard case .done = model.slice else {
            Issue.record("not sliced: \(model.slice)")
            return
        }
        let check = try #require(model.check)
        #expect(check.isPassing, "\(check.findings.filter { $0.severity == .failure })")

        await model.loadPreview()
        guard case .loaded(let document) = model.preview else {
            Issue.record("no preview: \(model.preview)")
            return
        }
        // Above the first layers there's only the part: no skirt, no line that primes the nozzle.
        let lines = document.moves.filter { $0.kind == .extrusion && $0.end.z > 2 && $0.end.z < 4 }
        let printed = try #require(Self.middle(of: lines.map { SIMD2(Double($0.end.x), Double($0.end.y)) }))
        let expected = SIMD2(origin.x + place.x, origin.y + place.y)
        #expect(simd_distance(printed, expected) < 0.3, "printed around \(printed)")

        // The preview draws the bed's outline from the file, and the part in the same coordinates.
        let outline = try #require(document.metadata.bedShape)
        let corner = outline.reduce(outline[0], simd_min)
        #expect(corner == origin)
        #expect(simd_distance(printed - corner, SIMD2(place.x, place.y)) < 0.3)
    }

    @Test("A saved printer whose bed starts at 5 mm may print near its far edge")
    func farEdge() async throws {
        let record = SlicingTests.record(model: "CR-6 SE", volume: .init(x: 225, y: 235, z: 250))
        let model = WorkspaceModel.test(slicer: SlicerEngines.default, printer: record, checker: SlicerEngines.checker)
        await model.loadProfiles()
        let id = try #require(model.editor.add([ImportedObject(name: "Edge", mesh: .box(size: [20, 20, 5]))]).first)
        model.editor.setTransform(id, ObjectTransform(position: [214, 100, 2.5]))
        #expect(model.editor.plate.allFit)
        model.startSlice()
        await model.waitForSlice()
        let check = try #require(model.check)
        // The check takes every bed to start at 0,0, so it refuses this right slice
        // (h3ckman/forge-ios#489); it errs on the strict side.
        withKnownIssue("The G-code check doesn't know that this bed starts at 5 mm") {
            #expect(check.isPassing)
        }
    }

    /// The K1's screen shows two sizes; the Ender-3 Pro's shows none.
    @Test("The file has the pictures that the printer's screen shows", arguments: [
        ("Creality K1 (0.4 nozzle)", [SIMD2(96, 96), SIMD2(300, 300)]),
        ("Creality Ender-3 Pro 0.4 nozzle", []),
    ])
    func screenPictures(printer: String, sizes: [SIMD2<Int>]) async throws {
        let model = WorkspaceModel.test(slicer: SlicerEngines.default)
        await model.loadProfiles()
        model.picks.printer = try #require(model.profiles.printers.first { $0.name == printer }).id
        model.addTestCube()
        model.startSlice()
        await model.waitForSlice()
        let gcode = try #require(model.result?.gcode, "not sliced: \(model.slice)")
        let pictures = try await GCodeDocument(contentsOf: gcode).metadata.thumbnails
        #expect(pictures.map { SIMD2($0.width, $0.height) } == sizes)
        #expect(pictures.allSatisfy { UIImage(data: $0.data) != nil })
    }

    /// Without both, choosing the printer would leave the bed of the one before on the plate.
    @Test("Every printer the app offers has a bed and a height")
    func everyPrinterHasABed() async {
        let model = WorkspaceModel.test(slicer: SlicerEngines.default)
        await model.loadProfiles()
        #expect(!model.profiles.printers.isEmpty)
        let missing = model.profiles.printers.filter { printer in
            guard let size = printer.machine?.volume.max else { return true }
            return min(size.x, size.y, size.z) <= 0
        }
        #expect(missing.map(\.name) == [])
    }

    private static func middle(of points: [SIMD2<Double>]) -> SIMD2<Double>? {
        guard let first = points.first else { return nil }
        return (points.reduce(first, simd_min) + points.reduce(first, simd_max)) / 2
    }

    /// The slicer's own bed temperatures for PLA on this printer (h3ckman/SlicerKit#144); the app
    /// names no build plate for them. The plate starts with Creality's PLA, the printer's own default.
    @Test("PLA on the Ender-3 Pro heats the bed as its filament says", arguments: [
        ("Generic PLA @System", 55), ("Generic PLA @Creality", 60),
    ])
    func bedTemperatureForPLA(filament: String, celsius: Int) async throws {
        let model = WorkspaceModel.test(slicer: SlicerEngines.default)
        await model.loadProfiles()
        #expect(model.printerProfile?.name == "Creality Ender-3 Pro 0.4 nozzle")
        #expect(model.filamentChoices.first { $0.id == model.picks.filament }?.name == "Generic PLA @Creality")
        model.picks.filament = try #require(model.filamentChoices.first { $0.name == filament }).id
        model.addTestCube()
        model.startSlice()
        await model.waitForSlice()
        let gcode = try String(contentsOf: try #require(model.result?.gcode), encoding: .utf8)
        let targets = gcode.matches(of: /(?m)^M1[49]0 S(\d+)/).compactMap { Int($0.1) }.filter { $0 > 0 }
        #expect(!targets.isEmpty)
        #expect(Set(targets) == [celsius])
    }

    /// The slicer carries Creality's printers only (h3ckman/forge-ios#481).
    @Test("A saved printer is found among the slicer's own by its model, and another maker's isn't", arguments: [
        ("Ender-3 Pro", "Creality Ender-3 Pro 0.4 nozzle"), ("CR-6 SE", "Creality CR-6 SE 0.4 nozzle"), ("CORE One", nil),
    ] as [(String, String?)])
    func savedPrinter(model name: String, profile: String?) async {
        let model = WorkspaceModel.test(slicer: SlicerEngines.default, printer: SlicingTests.record(model: name))
        await model.loadProfiles()
        #expect(model.printerProfile?.name == profile)
        #expect((model.selection == nil) == (profile == nil))
    }
}
