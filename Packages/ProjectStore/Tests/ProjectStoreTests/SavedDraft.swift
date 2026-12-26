// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ProjectFormat
import ProjectStore

/// A made-up project holding one saved draft, in a temporary folder of its own, for the tests
/// that continue it and save it back.
struct SavedDraft {
    static let folder = "captures/2026-12-10T1532"
    static let created = Date(timeIntervalSince1970: 1_796_916_720)

    let root: URL
    let project: URL
    /// Where Continue copies the draft.
    let staging: URL
    var location: ProjectLocation { .onThisDevice(root) }
    var capture: URL { project.appendingPathComponent(Self.folder, isDirectory: true) }
    var captureFile: URL { capture.appendingPathComponent(CaptureRecord.fileName) }

    init(name: String = "A hook") throws {
        let base = FileManager.default.temporaryDirectory.appendingPathComponent("saved-draft-\(UUID().uuidString)", isDirectory: true)
        root = base.appendingPathComponent("Library", isDirectory: true)
        project = root.appendingPathComponent(name, isDirectory: true)
        staging = base.appendingPathComponent("Staging", isDirectory: true)
        try write(Self.record, to: Self.folder)
        for file in ["photos/photo-001.heic", "photos/photo-002.jpg", "depth/photo-001.png", "depth/photo-001.json",
                     "images/IMG_0001.HEIC", "images/IMG_0002.HEIC", "checkpoint/state/poses.bin"] {
            try write("project's \(file)", to: "\(Self.folder)/\(file)")
        }
        // A key this version doesn't know, and a file of the person's own.
        try write(#"{"captures":["captures/2026-12-10T1532"],"created":"2026-12-10T15:32:00Z","format":1,"name":"A hook","shelf":{"row":3}}"#, to: "forge.json")
        try write("caliper notes", to: "My notes.txt")
    }

    static let record = CaptureRecord(
        created: created, description: "A hook",
        photos: [CapturePhoto(file: "photos/photo-001.heic", taken: created, depth: CapturePhotoDepth(file: "depth/photo-001.png", intrinsics: "depth/photo-001.json")),
                 CapturePhoto(file: "photos/photo-002.jpg", taken: created)],
        objectCaptureImages: "images",
        dimensions: [PartDimension(label: "Rail", prompt: "holdsWidth", readings: [
            DimensionReading(valueMM: 27, source: .lidar, toleranceMM: 9, taken: created),
            DimensionReading(valueMM: 25.2, source: .typed, taken: created),
            DimensionReading(valueMM: 26, source: .aiInferred, taken: created, aiProvider: "Apple on device"),
        ])],
        goal: .part, aiAssistance: .help, partShape: "holder")

    func write(_ record: CaptureRecord, to folder: String) throws {
        try write(String(decoding: JSONEncoder.forge.encode(record), as: UTF8.self), to: "\(folder)/\(CaptureRecord.fileName)")
    }

    func write(_ text: String, to path: String, in base: URL? = nil) throws {
        let url = (base ?? project).appendingPathComponent(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
    }

    func read() async throws -> SavedCapture {
        try await SavedCapture.newest(in: project, at: location, copyingTo: staging)
    }

    /// Everything in the Library folder: each file's contents by its path, folders as `nil`.
    func contents() throws -> [String: Data?] { try Self.contents(of: root) }

    static func contents(of folder: URL) throws -> [String: Data?] {
        var found: [String: Data?] = [:]
        for path in try FileManager.default.subpathsOfDirectory(atPath: folder.path) {
            var isFolder: ObjCBool = false
            let url = folder.appendingPathComponent(path)
            _ = FileManager.default.fileExists(atPath: url.path, isDirectory: &isFolder)
            found.updateValue(isFolder.boolValue ? nil : try Data(contentsOf: url), forKey: path)
        }
        return found
    }

    func setMode(_ mode: Int, of url: URL) throws {
        try FileManager.default.setAttributes([.posixPermissions: mode], ofItemAtPath: url.path)
    }

    func remove() {
        try? FileManager.default.removeItem(at: root.deletingLastPathComponent())
    }
}
