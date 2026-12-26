// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ProjectFormat
import ProjectStore
@testable import Forge

/// A made-up project holding a saved draft, in a Library folder of its own, and a second folder
/// that stands for the save location.
@MainActor
struct SavedDraftProject {
    static let folder = "captures/2026-12-10T1532"
    static let created = Date(timeIntervalSince1970: 1_796_916_720)

    /// A block with every size Make It needs, an AI value among them, and two photos.
    static let record = CaptureRecord(
        created: created, description: "A block",
        photos: [CapturePhoto(file: "photos/photo-001.heic", taken: created, depth: CapturePhotoDepth(file: "depth/photo-001.png", intrinsics: "depth/photo-001.json")),
                 CapturePhoto(file: "photos/photo-002.jpg", taken: created)],
        objectCaptureImages: "images",
        dimensions: [
            PartDimension(label: "Width", prompt: DimensionPrompt.width.id, readings: [
                DimensionReading(valueMM: 21, source: .lidar, toleranceMM: 4, taken: created),
                DimensionReading(valueMM: 20, source: .typed, taken: created)]),
            PartDimension(label: "Depth", prompt: DimensionPrompt.depth.id, readings: [
                DimensionReading(valueMM: 30, source: .aiInferred, taken: created, aiProvider: "Apple on device")]),
            PartDimension(label: "Height", prompt: DimensionPrompt.height.id, readings: [
                DimensionReading(valueMM: 10, source: .typed, taken: created)]),
        ],
        goal: .part, aiAssistance: .help, partShape: "block")

    static let files = ["photos/photo-001.heic", "photos/photo-002.jpg", "depth/photo-001.png", "depth/photo-001.json",
                        "images/IMG_0001.HEIC", "checkpoint/state.bin"]

    let base: URL
    /// The Library folder the project is in, and another that new projects save to.
    let library: URL
    let elsewhere: URL
    let project: URL
    var location: ProjectLocation { .onThisDevice(library) }
    var saveLocation: ProjectLocation { .onThisDevice(elsewhere) }
    var capture: URL { project.appendingPathComponent(Self.folder, isDirectory: true) }

    init(_ record: CaptureRecord = record) throws {
        base = FileManager.default.temporaryDirectory.appendingPathComponent("continue-draft-\(UUID().uuidString)", isDirectory: true)
        library = base.appendingPathComponent("Library", isDirectory: true)
        elsewhere = base.appendingPathComponent("Elsewhere", isDirectory: true)
        project = library.appendingPathComponent("First Name", isDirectory: true)
        try FileManager.default.createDirectory(at: elsewhere, withIntermediateDirectories: true)
        for file in Self.files { try write("project's \(file)", to: "\(Self.folder)/\(file)") }
        try write(record)
        try write(#"{"captures":["captures/2026-12-10T1532"],"created":"2026-12-10T15:32:00Z","format":1,"name":"First Name","shelf":3}"#, to: "forge.json")
    }

    func write(_ text: String, to path: String) throws {
        let url = project.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
    }

    func write(_ record: CaptureRecord) throws {
        try write(String(decoding: JSONEncoder.forge.encode(record), as: UTF8.self), to: "\(Self.folder)/capture.json")
    }

    /// The draft opened in `flow`, as Continue does it.
    func open(in flow: CreateFlow, router: AppRouter = AppRouter()) async {
        await LibraryDraftOpener().open(project, at: location, in: flow, router: router)
    }

    func savedRecord() throws -> CaptureRecord {
        try JSONDecoder.forge.decode(CaptureRecord.self, from: Data(contentsOf: capture.appendingPathComponent("capture.json")))
    }

    /// Every file under both Library folders with its contents, folders as `nil`.
    func contents() throws -> [String: Data?] {
        var found: [String: Data?] = [:]
        for path in try FileManager.default.subpathsOfDirectory(atPath: base.path) {
            var isFolder: ObjCBool = false
            let url = base.appendingPathComponent(path)
            _ = FileManager.default.fileExists(atPath: url.path, isDirectory: &isFolder)
            found.updateValue(isFolder.boolValue ? nil : try Data(contentsOf: url), forKey: path)
        }
        return found
    }

    /// What of `before` changed or went, and what's new, each relative to the project.
    func changes(since before: [String: Data?]) throws -> (changed: Set<String>, added: Set<String>) {
        let after = try contents()
        func relative(_ paths: some Sequence<String>) -> Set<String> {
            Set(paths.map { $0.hasPrefix("Library/First Name/") ? String($0.dropFirst("Library/First Name/".count)) : $0 })
        }
        return (relative(before.keys.filter { after[$0] != before[$0] }), relative(after.keys.filter { before[$0] == nil }))
    }

    func remove() { try? FileManager.default.removeItem(at: base) }
}
