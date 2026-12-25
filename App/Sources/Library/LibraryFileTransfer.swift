// SPDX-License-Identifier: AGPL-3.0-only
import CoreTransferable
import Foundation
import ProjectFormat
import ProjectStore
import UniformTypeIdentifiers

/// A Library file as Share sends it: a copy read through the folder's access (an iCloud-only
/// file downloads first) into the export staging folder, under `name`. The
/// original is only read (forge D-12).
///
/// App-side until ForgeUI has it (kit gap).
struct LibraryFileTransfer: Transferable, Identifiable {
    let file: ProjectFile
    let location: ProjectLocation
    /// What the copy is called (`ProjectsStore.leavingName(of:)`).
    let name: String

    var id: URL { file.url }

    /// The symbol Share's preview shows.
    var systemImage: String {
        if file.kind == .gcode { return "doc.text" }
        return file.isUSDZ ? "camera.viewfinder" : "cube"
    }

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .data) { transfer in
            SentTransferredFile(try await transfer.staged())
        }
        .suggestedFileName { $0.name }
    }

    /// Each file with the location that reaches it.
    @MainActor static func of(_ files: [ProjectFile], store: ProjectsStore) -> [LibraryFileTransfer] {
        files.map { LibraryFileTransfer(file: $0, location: store.location(of: $0.url), name: store.leavingName(of: $0.url)) }
    }

    /// Copies the file into its own folder under `ExportStaging.folder`, so two files with the
    /// same name never meet, and returns the copy.
    func staged(in staging: URL = ExportStaging.folder) async throws -> URL {
        let folder = staging.appendingPathComponent("Share-\(UUID().uuidString)", isDirectory: true)
        let copy = folder.appendingPathComponent(name)
        try await FolderAccess.read(file.url, in: location) { readable in
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try FileManager.default.copyItem(at: readable, to: copy)
        }
        return copy
    }
}
