// SPDX-License-Identifier: MPL-2.0
import Foundation
import Testing
@testable import PrinterKit

@Suite("Export")
struct ExportTests {
    func makeFolder() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("pk-export-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    @Test("Writes never overwrite, and read back to verify")
    func uniqueNames() async throws {
        let folder = try makeFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let export = ExportConnection(folder: folder, coordinatesWrites: false)
        try await export.connect()
        #expect(await export.connectionState == .connected)

        let first = try await export.upload(Data("A".utf8), filename: "cube.gcode")
        let second = try await export.upload(Data("B".utf8), filename: "cube.gcode")
        let nested = try await export.upload(Data("C".utf8), filename: "cube.gcode", options: UploadOptions(folder: "forge/plates"))
        #expect(first.file.path == "cube.gcode")
        #expect(second.file.path == "cube 2.gcode")
        #expect(nested.file.path == "forge/plates/cube.gcode")
        #expect(try String(contentsOf: folder.appendingPathComponent("cube.gcode"), encoding: .utf8) == "A")
        #expect(try String(contentsOf: folder.appendingPathComponent("cube 2.gcode"), encoding: .utf8) == "B")

        try Data("x".utf8).write(to: folder.appendingPathComponent("notes.txt"))
        let listed = try await export.files().map(\.path).sorted()
        #expect(listed == ["cube 2.gcode", "cube.gcode", "forge/plates/cube.gcode"])
    }

    @Test("No starting, no unsafe names, no deleting the person's files")
    func refusals() async throws {
        let folder = try makeFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let export = ExportConnection(folder: folder, coordinatesWrites: false)
        try await export.connect()

        await #expect(throws: PrinterError.self) { try await export.upload(Data(), filename: "a.gcode", options: UploadOptions(startPrint: true)) }
        await #expect(throws: PrinterError.self) { try await export.upload(Data(), filename: "../escape.gcode") }
        await #expect(throws: PrinterError.self) { try await export.upload(Data(), filename: "a.gcode", options: UploadOptions(folder: "../up")) }

        try Data("mine".utf8).write(to: folder.appendingPathComponent("theirs.gcode"))
        await #expect(throws: PrinterError.notAllowed("Thingforge only removes files it exported in this session.")) {
            try await export.deleteFile("theirs.gcode")
        }
        #expect(FileManager.default.fileExists(atPath: folder.appendingPathComponent("theirs.gcode").path))

        let written = try await export.upload(Data("ok".utf8), filename: "ours.gcode")
        try await export.deleteFile(written.file.path)
        #expect(!FileManager.default.fileExists(atPath: folder.appendingPathComponent("ours.gcode").path))
    }

    @Test("A missing folder can't connect; the snapshot is empty and capabilities are upload only")
    func missingFolder() async throws {
        let export = ExportConnection(folder: FileManager.default.temporaryDirectory.appendingPathComponent("pk-missing-\(UUID().uuidString)"))
        await #expect(throws: PrinterError.self) { try await export.connect() }
        #expect(await export.capabilities == [.fileUploading])
        #expect(PrinterCapability.adopted(by: export) == [.fileUploading])
        #expect(await export.currentSnapshot == PrinterSnapshot())
    }
}
