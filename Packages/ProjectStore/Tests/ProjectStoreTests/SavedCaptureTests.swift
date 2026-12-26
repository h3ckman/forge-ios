// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ProjectFormat
import ProjectStore
import Testing

@Suite("Reading a saved draft to continue it (forge-ios#473)", .enabled(if: SystemServices.available))
struct SavedCaptureTests {
    @Test("The draft comes back whole, and the project is only read")
    func readsWhole() async throws {
        let draft = try SavedDraft()
        defer { draft.remove() }
        // Files that aren't the draft's own stay where they are.
        try draft.write("{}", to: "\(SavedDraft.folder)/request.json")
        try draft.write("an orphan", to: "\(SavedDraft.folder)/photos/photo-003.heic")
        let before = try draft.contents()
        let saved = try await draft.read()

        #expect(saved.record.description == "A hook")
        #expect(saved.record.dimensions == SavedDraft.record.dimensions)
        #expect(saved.record.partShape == "holder")
        #expect(saved.folder == SavedDraft.folder)
        #expect(saved.project == draft.project)
        #expect(saved.location == draft.location)
        #expect(saved.paths.isSuperset(of: ["request.json", "photos/photo-003.heic", "images", "images/IMG_0001.HEIC", "capture.json"]))
        #expect(try draft.contents() == before)

        let staged = try SavedDraft.contents(of: draft.staging).filter { $0.value != nil }
        let own = ["photos/photo-001.heic", "photos/photo-002.jpg", "depth/photo-001.png", "depth/photo-001.json",
                   "images/IMG_0001.HEIC", "images/IMG_0002.HEIC", "checkpoint/state/poses.bin"]
        #expect(Set(staged.keys) == Set(own.map { "\(SavedDraft.folder)/\($0)" }))
        for file in own { #expect(staged["\(SavedDraft.folder)/\(file)"] == Data("project's \(file)".utf8)) }
    }

    @Test("The newest of several captures is the draft, by when it was taken")
    func newestWins() async throws {
        let draft = try SavedDraft()
        defer { draft.remove() }
        try draft.write(CaptureRecord(created: SavedDraft.created.addingTimeInterval(86_400), description: "Newer"), to: "captures/Another try")
        try draft.write(CaptureRecord(created: SavedDraft.created.addingTimeInterval(-86_400), description: "Older"), to: "captures/2026-12-09T1532")
        let saved = try await draft.read()
        #expect(saved.record.description == "Newer")
        #expect(saved.folder == "captures/Another try")
    }

    /// An older draft in place of the one asked for would look like lost work.
    @Test("A newest capture that can't be read isn't passed over for an older one")
    func newestUnreadable() async throws {
        let draft = try SavedDraft()
        defer { draft.remove() }
        try draft.write("not json", to: "captures/2026-12-11T0900/capture.json")
        await #expect(throws: SavedCapture.ReadError.unreadable) { try await draft.read() }
    }

    @Test("A capture holding more than this version reads isn't opened", arguments: [
        #""format" : 2"#, #""format" : 1, "notes" : "for the hall""#,
    ])
    func newerVersion(_ change: String) async throws {
        let draft = try SavedDraft()
        defer { draft.remove() }
        let text = try String(contentsOf: draft.captureFile, encoding: .utf8)
        try draft.write(text.replacingOccurrences(of: #""format" : 1"#, with: change), to: "\(SavedDraft.folder)/capture.json")
        await #expect(throws: SavedCapture.ReadError.newerVersion) { try await draft.read() }
        #expect(!FileManager.default.fileExists(atPath: draft.staging.path))
    }

    @Test("A draft with anything still only in iCloud isn't opened in part", arguments: [
        "capture.json", "photos/photo-002.jpg", "depth/photo-001.json", "images/IMG_0002.HEIC", "checkpoint/state/poses.bin",
    ])
    func inCloud(_ file: String) async throws {
        let draft = try SavedDraft()
        defer { draft.remove() }
        // iCloud's placeholder stands where the file was.
        let url = draft.capture.appendingPathComponent(file)
        try FileManager.default.removeItem(at: url)
        try Data().write(to: url.deletingLastPathComponent().appendingPathComponent(".\(url.lastPathComponent).icloud"))
        await #expect(throws: SavedCapture.ReadError.inCloudOnly) { try await draft.read() }
        #expect(!FileManager.default.fileExists(atPath: draft.staging.path))
        #expect(SavedCapture.exists(in: draft.project))
    }

    @Test("A draft missing a file says which", arguments: ["photos/photo-002.jpg", "depth/photo-001.png", "images"])
    func missing(_ file: String) async throws {
        let draft = try SavedDraft()
        defer { draft.remove() }
        try FileManager.default.removeItem(at: draft.capture.appendingPathComponent(file))
        await #expect(throws: SavedCapture.ReadError.missingFile(file)) { try await draft.read() }
        #expect(!FileManager.default.fileExists(atPath: draft.staging.path))
    }

    @Test("A path that leaves the capture's folder is never followed", arguments: ["../../../My notes.txt", "/etc/hosts", "photos/../../x.heic"])
    func pathsStayInside(_ path: String) async throws {
        let draft = try SavedDraft()
        defer { draft.remove() }
        var record = SavedDraft.record
        record.photos[0].file = path
        try draft.write(record, to: SavedDraft.folder)
        await #expect(throws: SavedCapture.ReadError.unreadable) { try await draft.read() }
    }

    @Test("A project without a capture, or that's gone, has nothing to continue")
    func nothingThere() async throws {
        let draft = try SavedDraft()
        defer { draft.remove() }
        #expect(SavedCapture.exists(in: draft.project))
        try FileManager.default.removeItem(at: draft.project.appendingPathComponent("captures"))
        #expect(!SavedCapture.exists(in: draft.project))
        await #expect(throws: SavedCapture.ReadError.noCapture) { try await draft.read() }
        try FileManager.default.removeItem(at: draft.project)
        await #expect(throws: SavedCapture.ReadError.noCapture) { try await draft.read() }
    }

    @Test("The same capture read twice is the same until its file changes")
    func sameCapture() async throws {
        let draft = try SavedDraft()
        defer { draft.remove() }
        let first = try await draft.read()
        let again = try await SavedCapture.newest(in: draft.project, at: draft.location, copyingTo: draft.staging.appendingPathComponent("2"))
        #expect(first.isSame(as: again))
        var record = SavedDraft.record
        record.description = "Changed on the iPad"
        try draft.write(record, to: SavedDraft.folder)
        let changed = try await SavedCapture.newest(in: draft.project, at: draft.location, copyingTo: draft.staging.appendingPathComponent("3"))
        #expect(!first.isSame(as: changed))
    }
}
