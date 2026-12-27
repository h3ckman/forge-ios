// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import PrinterKit
import Testing
@testable import Forge

/// Export says which printer the G-code was made for, since it's right for no other
/// (h3ckman/forge-ios#481).
@Suite("Export names the printer") @MainActor struct ExportNoteTests {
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
        #expect(PlateHandOffView.exportNote(for: result) == Self.ender)
    }

    @Test("In Library, from the record beside the file")
    func library() async throws {
        let result = try await Self.sliced()
        let gcode = try #require(result.gcode)
        let printer = SliceRecord.printer(ofGCodeAt: gcode)
        #expect(printer == "Creality Ender-3 Pro 0.4 nozzle")
        #expect(LibraryPrintSheetView.exportNote(madeFor: printer) == Self.ender)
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
        #expect(LibraryPrintSheetView.exportNote(madeFor: nil) == Self.unknown)
        #expect(PlateHandOffView.exportNote(for: nil) == Self.unknown)
    }
}
