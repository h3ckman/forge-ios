// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Observation
import PrinterKit

/// The plate's Print flow: the slice's G-code and the printer it goes to, shared by the Print
/// page and Before Printing. One per open plate.
@MainActor
@Observable
final class PlateHandOff {
    let model: WorkspaceModel
    /// The flow's own connection to the plate's printer, apart from the Printer tab's.
    let store: PrinterStore
    /// The G-code, read when the Print page appears.
    private(set) var data: Data?
    /// What the last upload, save or print came to.
    private(set) var status: String?
    /// Uploading or saving.
    private(set) var isWorking = false

    init(model: WorkspaceModel, store: PrinterStore = PrinterStore()) {
        self.model = model
        self.store = store
    }

    /// Reads the G-code and connects the plate's printer.
    func open() async {
        guard model.printBlocker == nil, let url = model.result?.gcode else { return }
        data = try? await Task.detached { try Data(contentsOf: url) }.value
        if let printer = model.printer { store.connect(to: printer) }
    }

    func hangUp() async { await store.disconnect() }

    // MARK: Print

    /// Pushes Before Printing for the slice.
    func showBeforePrinting() {
        guard let data, let gcode = model.result?.gcode else { return }
        let route = PreflightRoute(filename: model.gcodeFilename, data: data, requirements: requirements)
        model.inspectorPath.append(.beforePrinting(route, gcode: gcode))
    }

    /// Why the slice at `gcode`, open in Before Printing, can't start, or nil.
    func startBlocker(for gcode: URL) -> String? { nil }

    /// What the slice needs from the printer: the G-code's nozzle and bed, and the filament's material.
    private var requirements: PrintRequirements {
        var needs = model.result?.gcode.map { PrintRequirements(gcodeAt: $0) } ?? PrintRequirements()
        let filament = model.result?.provenance?.profiles.first { $0.kind == "filament" }?.name
        needs.material = filament.flatMap(Self.material(in:))
        return needs
    }

    /// The material a filament profile is for, from its name ("Generic PETG @System" → "PETG").
    static func material(in name: String) -> String? {
        let materials = ["PETG", "PLA", "ABS", "ASA", "TPU", "PCTG", "PC", "PA", "PVA", "HIPS", "PET"]
        let words = name.uppercased().split { !$0.isLetter && !$0.isNumber && $0 != "+" }.map { String($0.trimmingCharacters(in: ["+"])) }
        return materials.first { words.contains($0) }
    }

    /// Start Print started the print.
    func started(_ result: UploadResult) {
        status = String(localized: "Printing \(result.file.path) on \(model.printer?.name ?? store.printerName).", table: "Plate",
                        comment: "Plate: hand-off after Start Print; the file's path on the printer, then the printer")
    }

    // MARK: Upload and export

    /// Puts the file on the printer without starting it.
    func upload() async {
        guard let data else { return }
        isWorking = true
        defer { isWorking = false }
        if let result = await store.send(data, filename: model.gcodeFilename) {
            status = String(localized: "On the printer as \(result.file.path). Start it from the printer, or use Print.", table: "Plate",
                            comment: "Plate: hand-off after Upload Only; the file's path on the printer")
        } else if let error = store.lastError {
            status = error
        }
    }

    /// The Export connector, writing into the picked folder (Files, an SD card).
    func save(to folder: URL) async {
        guard let data else { return }
        isWorking = true
        defer { isWorking = false }
        let scoped = folder.startAccessingSecurityScopedResource()
        defer { if scoped { folder.stopAccessingSecurityScopedResource() } }
        do {
            let export = ExportConnection(folder: folder)
            try await export.connect()
            let result = try await export.upload(data, filename: model.gcodeFilename)
            status = String(localized: "Saved as \(result.file.path) in \(folder.lastPathComponent).", table: "Plate",
                            comment: "Plate: hand-off after saving; the file's name, then the folder")
        } catch {
            status = error.localizedDescription
        }
    }
}
