// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ProjectFormat
@testable import ProjectStore
import Testing

/// Someone else writing in the project while a continued draft is saved into it: another device,
/// through iCloud, or the Files app. Each test steps in at one copy of the save.
@Suite("A project that changes while a draft is saved into it (forge-ios#473)", .serialized, .enabled(if: SystemServices.available))
struct ProjectUpdateRaceTests {
    /// What another writer saw and did, on its own thread.
    private final class Notes: @unchecked Sendable {
        // Guarded by `lock`.
        private let lock = NSLock()
        private var copies: [String] = []
        private var seen: Data?

        /// Notes the copy of `file` and says how many came before it.
        func copied(_ file: URL) -> Int { lock.withLock { copies.append(file.lastPathComponent); return copies.count - 1 } }
        var found: Data? {
            get { lock.withLock { seen } }
            set { lock.withLock { seen = newValue } }
        }
    }

    /// The draft in other words with a second walk-around of three images, its files staged.
    private func changed(_ saved: SavedCapture, in draft: SavedDraft) throws -> CaptureRecord {
        var record = saved.record
        record.description = "Mine"
        record.objectCaptureImages = "images-2"
        for n in 1...3 { try draft.write("image \(n)", to: "\(SavedDraft.folder)/images-2/IMG_000\(n).HEIC", in: draft.staging) }
        try draft.write("a model", to: "v1/A hook.stl", in: draft.staging)
        return record
    }

    private var theirs: Data {
        get throws {
            var record = SavedDraft.record
            record.description = "Changed on the iPad"
            return try JSONEncoder.forge.encode(record)
        }
    }

    /// `draft.contents()` with `data` at `path`, in the project.
    private func contents(_ before: [String: Data?], in draft: SavedDraft, with data: Data, at path: String) -> [String: Data?] {
        var contents = before
        contents.updateValue(data, forKey: "\(draft.project.lastPathComponent)/\(path)")
        return contents
    }

    /// A project named as a document package, such as "Case.rtfd", is coordinated as one file.
    @Test("A coordinated writer of capture.json waits until the save is done", .timeLimit(.minutes(1)), arguments: ["A hook", "A hook.rtfd"])
    func coordinatedWriterWaits(_ name: String) async throws {
        let draft = try SavedDraft(name: name)
        defer { draft.remove() }
        let saved = try await draft.read()
        let record = try changed(saved, in: draft)
        let theirs = try theirs, captureFile = draft.captureFile, notes = Notes()
        let (writes, wrote) = AsyncStream.makeStream(of: Void.self)
        try await ProjectWriter.updateProject(saved, with: record, from: draft.staging, adding: ["v1"]) { source, destination in
            try FileManager.default.copyItem(at: source, to: destination)
            guard notes.copied(source) == 0 else { return }
            Thread.detachNewThread {
                var error: NSError?
                NSFileCoordinator().coordinate(writingItemAt: captureFile, options: .forReplacing, error: &error) { url in
                    notes.found = try? Data(contentsOf: url)
                    try? theirs.write(to: url, options: .atomic)
                }
                wrote.finish()
            }
            // Time for a writer that isn't held off to get in.
            Thread.sleep(forTimeInterval: 0.5)
        }
        for await _ in writes {}
        let found = try #require(notes.found)
        #expect(try JSONDecoder.forge.decode(CaptureRecord.self, from: found) == record)
        #expect(try Data(contentsOf: captureFile) == theirs)
    }

    @Test("A capture.json changed during the save by a writer that doesn't coordinate stops it")
    func uncoordinatedWriterStops() async throws {
        let draft = try SavedDraft()
        defer { draft.remove() }
        let saved = try await draft.read()
        let record = try changed(saved, in: draft)
        let theirs = try theirs, captureFile = draft.captureFile, notes = Notes()
        let before = try draft.contents()
        await #expect(throws: ProjectWriter.WriteError.changedElsewhere) {
            try await ProjectWriter.updateProject(saved, with: record, from: draft.staging, adding: ["v1"]) { source, destination in
                try FileManager.default.copyItem(at: source, to: destination)
                if notes.copied(source) == 0 { try theirs.write(to: captureFile, options: .atomic) }
            }
        }
        #expect(try draft.contents() == contents(before, in: draft, with: theirs, at: "\(SavedDraft.folder)/capture.json"))
    }

    @Test("A project deleted during the save isn't made again")
    func deletedDuringTheSave() async throws {
        let draft = try SavedDraft()
        defer { draft.remove() }
        let saved = try await draft.read()
        let record = try changed(saved, in: draft)
        let project = draft.project, notes = Notes()
        await #expect(throws: ProjectWriter.WriteError.projectMissing) {
            try await ProjectWriter.updateProject(saved, with: record, from: draft.staging, adding: ["v1"]) { source, destination in
                try FileManager.default.copyItem(at: source, to: destination)
                if notes.copied(source) == 0 { try FileManager.default.removeItem(at: project) }
            }
        }
        #expect(try draft.contents().isEmpty)
    }

    /// The save fails at its last copy, once someone has put a file in the folder it made.
    @Test("A file someone else put in a new folder during a failed save stays", arguments: [
        "captures/2026-12-10T1532/images-2/theirs.HEIC", "v1/theirs.gcode",
    ])
    func theirFileStays(_ path: String) async throws {
        let draft = try SavedDraft()
        defer { draft.remove() }
        let saved = try await draft.read()
        let record = try changed(saved, in: draft)
        let before = try draft.contents()
        let their = draft.project.appendingPathComponent(path)
        await #expect(throws: CocoaError.self) {
            try await ProjectWriter.updateProject(saved, with: record, from: draft.staging, adding: ["v1"]) { source, destination in
                if destination.path.contains("/v1") {
                    try FileManager.default.createDirectory(at: their.deletingLastPathComponent(), withIntermediateDirectories: true)
                    try Data("theirs".utf8).write(to: their)
                    throw CocoaError(.fileWriteOutOfSpace)
                }
                try FileManager.default.copyItem(at: source, to: destination)
            }
        }
        var expected = contents(before, in: draft, with: Data("theirs".utf8), at: path)
        expected.updateValue(nil, forKey: "\(draft.project.lastPathComponent)/\((path as NSString).deletingLastPathComponent)")
        #expect(try draft.contents() == expected)
    }

    @Test("A name taken inside a folder during its copy stops the save and leaves no half-copied folder")
    func nameTakenInsideAFolder() async throws {
        let draft = try SavedDraft()
        defer { draft.remove() }
        let saved = try await draft.read()
        let record = try changed(saved, in: draft)
        let before = try draft.contents()
        let taken = draft.capture.appendingPathComponent("images-2/IMG_0003.HEIC"), notes = Notes()
        await #expect(throws: ProjectWriter.WriteError.changedElsewhere) {
            try await ProjectWriter.updateProject(saved, with: record, from: draft.staging, adding: ["v1"]) { source, destination in
                if notes.copied(source) == 0 {
                    try FileManager.default.createDirectory(at: taken.deletingLastPathComponent(), withIntermediateDirectories: true)
                    try Data("theirs".utf8).write(to: taken)
                }
                try FileManager.default.copyItem(at: source, to: destination)
            }
        }
        var expected = contents(before, in: draft, with: Data("theirs".utf8), at: "\(SavedDraft.folder)/images-2/IMG_0003.HEIC")
        expected.updateValue(nil, forKey: "A hook/\(SavedDraft.folder)/images-2")
        #expect(try draft.contents() == expected)
    }

    @Test("A failed save leaves no folder it made", arguments: ["/images-2", "/v1"])
    func noEmptyFolders(_ failing: String) async throws {
        let draft = try SavedDraft()
        defer { draft.remove() }
        let saved = try await draft.read()
        var record = try changed(saved, in: draft)
        record.photos.append(CapturePhoto(file: "more/deeper/photo.heic", taken: SavedDraft.created))
        try draft.write("staged", to: "\(SavedDraft.folder)/more/deeper/photo.heic", in: draft.staging)
        // An empty folder of the draft's.
        try FileManager.default.createDirectory(at: draft.staging.appendingPathComponent("\(SavedDraft.folder)/checkpoint-2/state"), withIntermediateDirectories: true)
        let before = try draft.contents()
        await #expect(throws: CocoaError.self) {
            try await ProjectWriter.updateProject(saved, with: record, from: draft.staging, adding: ["v1"]) { source, destination in
                try FileManager.default.copyItem(at: source, to: destination)
                if destination.path.contains(failing) { throw CocoaError(.fileWriteOutOfSpace) }
            }
        }
        #expect(try draft.contents() == before)
    }
}
