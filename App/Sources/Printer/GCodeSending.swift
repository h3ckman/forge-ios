// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Observation
import PrinterKit
import UniformTypeIdentifiers

/// Sending G-code anywhere: a picked file is staged (copied into the app's staging folder) so it
/// can be shared, saved to Files or an SD card in a USB-C reader (the Export connector, tier 0),
/// sent to the connected printer, or uploaded and printed after the preflight (D-17).
@MainActor @Observable
final class GCodeSending {
    static let gcodeTypes: [UTType] = ["gcode", "bgcode", "gco"].compactMap { UTType(filenameExtension: $0, conformingTo: .data) }

    /// The staged copy of the picked file.
    private(set) var staged: URL?
    private(set) var data: Data?
    /// What the file asks of the printer, for the preflight.
    private(set) var requirements = PrintRequirements()
    /// The printer the file was made for, when a slice's record is beside the picked file.
    private(set) var madeFor: String?
    /// The last thing that happened, or went wrong.
    private(set) var status: String?
    private(set) var working = false
    /// Where the copy goes; whatever was there before is removed.
    private let staging: URL

    init(staging: URL = ExportStaging.folder) {
        self.staging = staging
    }

    /// Copies the picked file into the staging folder, so it can be shared and resent.
    func stage(_ url: URL) async {
        working = true
        defer { working = false }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            let bytes = try Data(contentsOf: url)
            let folder = staging
            for old in (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [] {
                try? FileManager.default.removeItem(at: old)   // our own staging copies only
            }
            let result = try await ExportConnection(folder: folder).upload(bytes, filename: url.lastPathComponent)
            let copy = folder.appendingPathComponent(result.file.path)
            staged = copy
            data = bytes
            requirements = PrintRequirements(gcodeAt: copy)
            madeFor = SliceRecord.printer(ofGCodeAt: url)
            status = nil
        } catch {
            status = error.localizedDescription
        }
    }

    /// The Export connector, writing into the picked folder (Files, an SD card).
    func save(to folder: URL) async {
        guard let data, let staged else { return }
        working = true
        defer { working = false }
        let scoped = folder.startAccessingSecurityScopedResource()
        defer { if scoped { folder.stopAccessingSecurityScopedResource() } }
        do {
            let export = ExportConnection(folder: folder)
            try await export.connect()
            let result = try await export.upload(data, filename: staged.lastPathComponent)
            status = String(localized: "Saved as \(result.file.path) in \(folder.lastPathComponent).")
        } catch {
            status = error.localizedDescription
        }
    }

    /// Uploads the file to the printer without starting it.
    func send(to store: PrinterStore) async {
        guard let data, let staged else { return }
        working = true
        defer { working = false }
        if let result = await store.send(data, filename: staged.lastPathComponent) {
            status = String(localized: "On the printer as \(result.file.path). Start it from the printer, or use Upload and Print.")
        }
    }

    /// The preflight started the print.
    func started(_ result: UploadResult) {
        status = String(localized: "Printing \(result.file.path).")
    }

    /// Whether the printer takes files: what Upload Only needs.
    static func canSend(to store: PrinterStore) -> Bool { store.can(.fileUploading) && !store.isExportOnly }
}
