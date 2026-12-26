// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ProjectFormat
import ProjectStore
import Testing

/// Saving a continued draft back: what a save may touch is `capture.json` and files that weren't
/// there (forge D-12), so each test compares the Library folder's whole list and contents.
@Suite("Saving a continued draft into its project (forge-ios#473)", .serialized, .enabled(if: SystemServices.available))
struct ProjectUpdateTests {
    /// The draft with two more photos, one with depth, a second walk-around and other words,
    /// its files staged.
    private func changed(_ saved: SavedCapture, in draft: SavedDraft) throws -> CaptureRecord {
        var record = saved.record
        record.description = "A hook for a wider rail"
        record.photos += [CapturePhoto(file: "photos/photo-003.heic", taken: SavedDraft.created,
                                       depth: CapturePhotoDepth(file: "depth/photo-003.png", intrinsics: "depth/photo-003.json")),
                          CapturePhoto(file: "photos/photo-004.heic", taken: SavedDraft.created)]
        record.objectCaptureImages = "images-2"
        for file in ["photos/photo-003.heic", "depth/photo-003.png", "depth/photo-003.json", "photos/photo-004.heic",
                     "images-2/IMG_0001.HEIC", "checkpoint-2/state/poses.bin"] {
            try draft.write("staged \(file)", to: "\(SavedDraft.folder)/\(file)", in: draft.staging)
        }
        return record
    }

    @Test("A save adds the new files and replaces capture.json, and changes nothing else")
    func addsAndReplaces() async throws {
        let draft = try SavedDraft()
        defer { draft.remove() }
        let before = try draft.contents()
        let saved = try await draft.read()
        let record = try changed(saved, in: draft)
        try draft.write("a model", to: "v1/A hook.stl", in: draft.staging)
        // Leftovers in staging that aren't the draft's.
        try draft.write("left over", to: ".scan-input/images-IMG_0001.HEIC", in: draft.staging)
        try draft.write("left over", to: "v2/half made.stl", in: draft.staging)
        try draft.write("left over", to: "\(SavedDraft.folder)/photos/photo-009.heic", in: draft.staging)
        try await ProjectWriter.updateProject(saved, with: record, from: draft.staging, adding: ["v1"])

        var after = try draft.contents()
        let file = "A hook/\(SavedDraft.folder)/capture.json"
        let written = try #require(after[file] ?? nil)
        #expect(try JSONDecoder.forge.decode(CaptureRecord.self, from: written) == record)
        after[file] = before[file]
        let added = Set(after.keys).subtracting(before.keys)
        #expect(added == Set(["v1", "v1/A hook.stl"].map { "A hook/\($0)" } + [
            "photos/photo-003.heic", "depth/photo-003.png", "depth/photo-003.json", "photos/photo-004.heic",
            "images-2", "images-2/IMG_0001.HEIC", "checkpoint-2", "checkpoint-2/state", "checkpoint-2/state/poses.bin",
        ].map { "A hook/\(SavedDraft.folder)/\($0)" }))
        #expect(after["A hook/\(SavedDraft.folder)/photos/photo-003.heic"] == Data("staged photos/photo-003.heic".utf8))
        // forge.json with its unknown key, the person's own file and every old photo and image.
        for (path, data) in before { #expect(after[path] == data, "\(path)") }
        #expect(try FileManager.default.contentsOfDirectory(atPath: draft.root.path) == ["A hook"])
    }

    @Test("A file that can't be copied partway leaves the project as it was")
    func copyFails() async throws {
        let draft = try SavedDraft()
        defer { draft.remove() }
        let before = try draft.contents()
        let saved = try await draft.read()
        let record = try changed(saved, in: draft)
        let blocked = draft.staging.appendingPathComponent("\(SavedDraft.folder)/photos/photo-004.heic")
        try draft.setMode(0o000, of: blocked)
        await #expect(throws: CocoaError.self) { try await ProjectWriter.updateProject(saved, with: record, from: draft.staging) }
        #expect(try draft.contents() == before)

        // Once it can be read, the same draft saves.
        try draft.setMode(0o644, of: blocked)
        try await ProjectWriter.updateProject(saved, with: record, from: draft.staging)
        #expect(try JSONDecoder.forge.decode(CaptureRecord.self, from: Data(contentsOf: draft.captureFile)) == record)
    }

    @Test("When capture.json can't be replaced, the files added before it go again")
    func replaceFails() async throws {
        let draft = try SavedDraft()
        defer { draft.remove() }
        let before = try draft.contents()
        let saved = try await draft.read()
        var record = saved.record
        record.photos.append(CapturePhoto(file: "photos/photo-003.heic", taken: SavedDraft.created))
        try draft.write("staged", to: "\(SavedDraft.folder)/photos/photo-003.heic", in: draft.staging)
        // `photos` takes the new photo; the capture's own folder takes no replacement.
        try draft.setMode(0o555, of: draft.capture)
        defer { try? draft.setMode(0o755, of: draft.capture) }
        await #expect(throws: CocoaError.self) { try await ProjectWriter.updateProject(saved, with: record, from: draft.staging) }
        #expect(try draft.contents() == before)
    }

    @Test("A capture changed since it was read is never overwritten")
    func changedElsewhere() async throws {
        let draft = try SavedDraft()
        defer { draft.remove() }
        let saved = try await draft.read()
        let record = try changed(saved, in: draft)
        var theirs = SavedDraft.record
        theirs.description = "Changed on the iPad"
        try draft.write(theirs, to: SavedDraft.folder)
        let before = try draft.contents()
        await #expect(throws: ProjectWriter.WriteError.changedElsewhere) {
            try await ProjectWriter.updateProject(saved, with: record, from: draft.staging)
        }
        #expect(try draft.contents() == before)
    }

    /// iCloud can bring another device's photo before its `capture.json`.
    @Test("A name taken since it was read stops the save, and that file stays", arguments: [
        "captures/2026-12-10T1532/photos/photo-004.heic", "captures/2026-12-10T1532/images-2/IMG_0001.HEIC", "v1/theirs.gcode",
        "captures/2026-12-10T1532/photos/.photo-004.heic.icloud",
    ])
    func nameTaken(_ path: String) async throws {
        let draft = try SavedDraft()
        defer { draft.remove() }
        let saved = try await draft.read()
        let record = try changed(saved, in: draft)
        try draft.write("a model", to: "v1/A hook.stl", in: draft.staging)
        try draft.write("theirs", to: path)
        let before = try draft.contents()
        await #expect(throws: ProjectWriter.WriteError.changedElsewhere) {
            try await ProjectWriter.updateProject(saved, with: record, from: draft.staging, adding: ["v1"])
        }
        #expect(try draft.contents() == before)
    }

    @Test("A project that's gone isn't made again")
    func projectMissing() async throws {
        let draft = try SavedDraft()
        defer { draft.remove() }
        let saved = try await draft.read()
        let record = try changed(saved, in: draft)
        try FileManager.default.removeItem(at: draft.project)
        await #expect(throws: ProjectWriter.WriteError.projectMissing) {
            try await ProjectWriter.updateProject(saved, with: record, from: draft.staging)
        }
        #expect(try draft.contents().isEmpty)
    }

    @Test("A save says the project changed, not that there's a new one")
    func announces() async throws {
        let draft = try SavedDraft()
        defer { draft.remove() }
        let saved = try await draft.read()
        let project = draft.project
        try await confirmation("updated") { updated in
            try await confirmation("created", expectedCount: 0) { created in
                let center = NotificationCenter.default
                let observers = [
                    center.addObserver(forName: ProjectWriter.didUpdateProject, object: nil, queue: nil) { if $0.object as? URL == project { updated() } },
                    center.addObserver(forName: ProjectWriter.didCreateProject, object: nil, queue: nil) { if $0.object as? URL == project { created() } },
                ]
                defer { observers.forEach(center.removeObserver) }
                try await ProjectWriter.updateProject(saved, with: saved.record, from: draft.staging)
            }
        }
    }
}
