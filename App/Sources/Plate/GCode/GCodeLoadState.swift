// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import GCodeKit
import PrinterKit
import ProjectStore

/// Where the G-code viewer stands with its file: reading it, showing it, or why it can't.
enum GCodeLoadState {
    case loading
    case loaded(GCodeDocument)
    case failed(String)

    /// Reads and parses the file off the main actor: a Library file through its folder's security
    /// scope (an iCloud file downloads first), a file another app handed over through its own.
    static func load(_ file: OpenedGCode) async -> GCodeLoadState {
        do {
            return .loaded(try await read(file))
        } catch {
            return .failed(error.localizedDescription)
        }
    }

    /// The file's bytes and what it needs from the printer, for Before Printing and Export.
    static func printable(_ file: OpenedGCode) async throws -> (data: Data, requirements: PrintRequirements) {
        if let location = file.location {
            return try await FolderAccess.read(file.url, in: location) { url in
                (try Data(contentsOf: url), PrintRequirements(gcodeAt: url))
            }
        }
        let url = file.url
        return try await Task.detached(priority: .userInitiated) {
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            return (try Data(contentsOf: url), PrintRequirements(gcodeAt: url))
        }.value
    }

    /// The printer the file was made for, from the slice's record beside it; nil when nothing says.
    static func madeFor(_ file: OpenedGCode) async -> String? {
        if let location = file.location { return await SliceRecord.printer(ofGCodeAt: file.url, in: location) }
        let url = file.url
        return await Task.detached(priority: .userInitiated) { SliceRecord.printer(ofGCodeAt: url) }.value
    }

    /// A copy to share, for a Library file whose folder's scope closes after reading; a file
    /// another app handed over is shared as it is.
    static func shareable(_ file: OpenedGCode) async throws -> URL {
        guard let location = file.location else { return file.url }
        let copy = ExportStaging.folder.appendingPathComponent(file.name)
        try await FolderAccess.read(file.url, in: location) { url in
            try? FileManager.default.removeItem(at: copy)
            try FileManager.default.copyItem(at: url, to: copy)
        }
        return copy
    }

    private static func read(_ file: OpenedGCode) async throws -> GCodeDocument {
        if let location = file.location {
            let data = try await FolderAccess.read(file.url, in: location) { try Data(contentsOf: $0) }
            return await Task.detached(priority: .userInitiated) { GCodeDocument(data: data) }.value
        }
        let url = file.url
        return try await Task.detached(priority: .userInitiated) {
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            return try await GCodeDocument(contentsOf: url)
        }.value
    }
}
