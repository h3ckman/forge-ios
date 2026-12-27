// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import PrinterKit
import Testing
@testable import Forge

/// Export and Before Printing say which printer the G-code was made for, since it's right for no
/// other (h3ckman/forge-ios#481).
@Suite("Export and Before Printing name the printer") @MainActor struct ExportNoteTests {
    private static let ender = "Made for Creality Ender-3 Pro 0.4 nozzle. Copy the file to its SD card or USB stick."
    private static let unknown = "Check that this file was made for your printer before you copy it to an SD card or USB stick."

    private static func sliced(for printer: PrinterRecord? = nil) async throws -> SliceResult {
        let model = WorkspaceModel.test(slicer: FakeSlicer(profiles: SlicingTests.orcaLike), printer: printer)
        await model.loadProfiles()
        model.addTestCube()
        model.startSlice()
        await model.waitForSlice()
        return try #require(model.result)
    }

    @Test("On the plate, with and without a saved printer", arguments: [SlicingTests.record(model: "Ender-3 Pro"), nil])
    func plate(printer: PrinterRecord?) async throws {
        let result = try await Self.sliced(for: printer)
        #expect(MadeForText.exportNote(result.printerName) == Self.ender)
    }

    @Test("In Library, from the record beside the file")
    func library() async throws {
        let result = try await Self.sliced()
        let gcode = try #require(result.gcode)
        let printer = SliceRecord.printer(ofGCodeAt: gcode)
        #expect(printer == "Creality Ender-3 Pro 0.4 nozzle")
        #expect(MadeForText.exportNote(printer) == Self.ender)
        // The record speaks for its own file only.
        #expect(SliceRecord.printer(ofGCodeAt: gcode.deletingLastPathComponent().appending(path: "other.gcode")) == nil)
    }

    @Test("A record with no printer profile names the saved printer")
    func recordWithoutProfiles() throws {
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try Data(#"{"format": "forge.slice", "version": 1, "profiles": [], "printer": {"name": "Workshop"}, "gcode": "vase.gcode"}"#.utf8)
            .write(to: folder.appending(path: SliceRecord.fileName))
        #expect(SliceRecord.printer(ofGCodeAt: folder.appending(path: "vase.gcode")) == "Workshop")
    }

    @Test("A file with no record says to check")
    func noRecord() {
        #expect(SliceRecord.printer(ofGCodeAt: URL.temporaryDirectory.appending(path: "\(UUID().uuidString)/benchy.gcode")) == nil)
        #expect(MadeForText.exportNote(nil) == Self.unknown)
    }

    // MARK: Before Printing

    @Test("Before Printing names the file's printer, or says it isn't known")
    func beforePrinting() {
        #expect(MadeForText.printer("Creality Ender-3 Pro 0.4 nozzle") == "Creality Ender-3 Pro 0.4 nozzle")
        #expect(MadeForText.printer(nil) == "Not known")
    }

    @Test("From the plate, it's the printer of the slice the page was opened for")
    func beforePrintingFromThePlate() async throws {
        let model = WorkspaceModel.test(slicer: FakeSlicer(profiles: SlicingTests.orcaLike), printer: SlicingTests.record(model: "Ender-3 Pro"))
        await model.loadProfiles()
        model.addTestCube()
        model.startSlice()
        await model.waitForSlice()
        let handOff = PlateHandOff(model: model)
        model.show(.handOff)
        await handOff.follow(.init(isOpen: true, gcode: model.printableGCode))
        try #require(handOff.data != nil)
        handOff.showBeforePrinting()
        #expect(handOff.madeFor == "Creality Ender-3 Pro 0.4 nozzle")

        model.picks.printer = "cr10-0.4"
        model.startSlice()
        await model.waitForSlice()
        #expect(model.result?.printerName == "Creality CR-10 0.4 nozzle")
        #expect(handOff.madeFor == "Creality Ender-3 Pro 0.4 nozzle", "the page is still for the first slice")
        await handOff.follow(.init(isOpen: false, gcode: nil))
    }

    @Test("In the G-code viewer, from the record beside a Library file or one another app handed over")
    func viewer() async throws {
        let gcode = try #require(try await Self.sliced().gcode)
        let folder = gcode.deletingLastPathComponent()
        let inLibrary = OpenedGCode(url: gcode, location: .onThisDevice(folder), name: "Hook.gcode")
        #expect(await GCodeLoadState.madeFor(inLibrary) == "Creality Ender-3 Pro 0.4 nozzle")
        #expect(await GCodeLoadState.madeFor(OpenedGCode(url: gcode)) == "Creality Ender-3 Pro 0.4 nozzle")
        #expect(await GCodeLoadState.madeFor(OpenedGCode(url: folder.appending(path: "other.gcode"))) == nil)
    }

    @Test("For a file chosen in Printer, and not for the next one without a record")
    func chosenFile() async throws {
        let gcode = try #require(try await Self.sliced().gcode)
        let staging = URL.temporaryDirectory.appending(path: "staging-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: staging, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: staging) }
        let sending = GCodeSending(staging: staging)
        await sending.stage(gcode)
        #expect(sending.madeFor == "Creality Ender-3 Pro 0.4 nozzle")

        let other = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).gcode")
        try Data("G28\n".utf8).write(to: other)
        defer { try? FileManager.default.removeItem(at: other) }
        await sending.stage(other)
        try #require(sending.staged?.lastPathComponent == other.lastPathComponent)
        #expect(sending.madeFor == nil)
    }
}
