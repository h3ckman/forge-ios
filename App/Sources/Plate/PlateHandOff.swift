// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Observation
import PrinterKit

/// The plate's Print flow: the slice's G-code and the printer it goes to, shared by the Print
/// page and Before Printing. One per open plate, which tells it what the flow needs (`follow(_:)`):
/// the pages come and go over each other, so none of them can say when the flow ends.
@MainActor
@Observable
final class PlateHandOff {
    /// What the flow needs now; a change is what `follow(_:)` acts on.
    struct Need: Hashable {
        /// The inspector is on the Print page, or on Before Printing over it.
        let isOpen: Bool
        /// The slice's G-code, while it can be handed over.
        let gcode: URL?
    }

    /// A slice's G-code, read from its file.
    private struct ReadSlice {
        let gcode: URL
        let data: Data
        /// A copy for Share, under the name the file leaves with.
        let shared: URL
    }

    let model: WorkspaceModel
    /// The flow's own connection to the plate's printer, apart from the Printer tab's.
    let store: PrinterStore
    private var read: ReadSlice?
    private var isOpen = false
    /// The flow ended while a print was being started, which keeps the connection until its answer.
    private var hangsUpAfterStart = false
    /// What the last upload, save or print of each slice came to, by its G-code.
    private var messages: [URL: String] = [:]
    /// Uploading or saving.
    private(set) var isWorking = false
    /// Start Print for the slice in Before Printing.
    private(set) var start = PreflightStart()

    init(model: WorkspaceModel, store: PrinterStore = PrinterStore()) {
        self.model = model
        self.store = store
    }

    /// The G-code of the slice the page shows; nil until it's read, and while the slice can't be
    /// handed over.
    var data: Data? {
        guard let read, read.gcode == model.printableGCode else { return nil }
        return read.data
    }

    /// The slice's file for Share, under its own name; nil when `data` is.
    var shareable: URL? { data == nil ? nil : read?.shared }

    /// What the last upload, save or print of the slice on the page came to.
    var status: String? { model.result?.gcode.flatMap { messages[$0] } }

    func need(inspectorIsShown: Bool) -> Need {
        Need(isOpen: inspectorIsShown && model.inspectorPath.contains(.handOff), gcode: model.printableGCode)
    }

    /// Connects the plate's printer and reads the slice once the flow is open and there's a slice
    /// to hand over, reads the next slice when there's a new one, and hangs up when the flow ends.
    func follow(_ need: Need) async {
        guard need.isOpen else {
            if isOpen { await hangUp() }
            return
        }
        isOpen = true
        hangsUpAfterStart = false
        guard let gcode = need.gcode else { return }
        if let printer = model.printer { store.connect(to: printer) }
        guard read?.gcode != gcode else { return }
        do {
            let name = model.gcodeFilename
            let slice = try await Task.detached {
                let folder = ExportStaging.folder.appending(path: "Share-\(UUID().uuidString)", directoryHint: .isDirectory)
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                let copy = folder.appending(path: name)
                try FileManager.default.copyItem(at: gcode, to: copy)
                return ReadSlice(gcode: gcode, data: try Data(contentsOf: gcode), shared: copy)
            }.value
            guard !Task.isCancelled else { return }
            read = slice
        } catch {
            guard !Task.isCancelled else { return }
            messages[gcode] = error.localizedDescription
        }
    }

    /// Ends the flow: the inspector left the Print page or closed, or the plate closed. While a
    /// print is being started the printer stays connected, and is hung up once that has its answer.
    func hangUp() async {
        isOpen = false
        read = nil
        messages = [:]
        guard !start.isStarting else {
            hangsUpAfterStart = true
            return
        }
        await store.disconnect()
    }

    // MARK: Print

    /// Pushes Before Printing for the slice.
    func showBeforePrinting() {
        guard !start.isStarting, let data, let gcode = model.printableGCode else { return }
        start = PreflightStart()
        let route = PreflightRoute(filename: model.gcodeFilename, data: data, requirements: requirements)
        model.inspectorPath.append(.beforePrinting(route, gcode: gcode))
    }

    /// Why the slice at `gcode`, open in Before Printing, can't start, or nil: the plate changed
    /// behind the page, or was sliced again, and the checks ticked there were for this slice; or
    /// its G-code check hasn't answered yet.
    func startBlocker(for gcode: URL) -> String? {
        if let blocker = model.printBlocker { return blocker }
        guard model.printableGCode == gcode else {
            return String(localized: "The plate was sliced again. Go back to print the new slice.", table: "Plate",
                          comment: "Before Printing, opened from the plate: the page is for an earlier slice")
        }
        guard model.awaitsCheck else { return nil }
        return String(localized: "The G-code is still being checked. You can start the print once that's done.", table: "Plate",
                      comment: "Before Printing, opened from the plate: the G-code check hasn't answered yet")
    }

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

    /// Start Print: uploads Before Printing's slice and starts it, then goes back to the Print page.
    /// Refused while `startBlocker(for:)` has a reason.
    func start(_ route: PreflightRoute, gcode: URL, clearance: Clearance) async {
        let start = start
        guard start.canStart, startBlocker(for: gcode) == nil else { return }
        await start.run(route.data, filename: route.filename, clearance: clearance, on: store) { result in
            messages[gcode] = String(localized: "Printing \(result.file.path) on \(model.printer?.name ?? store.printerName).", table: "Plate",
                                     comment: "Plate: hand-off after Start Print; the file's path on the printer, then the printer")
        }
        if start.phase == .started, case .beforePrinting? = model.inspectorPath.last { model.inspectorPath.removeLast() }
        if hangsUpAfterStart {
            hangsUpAfterStart = false
            await store.disconnect()
        }
    }

    // MARK: Upload and export

    /// Puts the file on the printer without starting it.
    func upload() async {
        guard let gcode = model.result?.gcode else { return }
        guard let data else { messages[gcode] = model.printBlocker; return }
        isWorking = true
        defer { isWorking = false }
        if let result = await store.send(data, filename: model.gcodeFilename) {
            messages[gcode] = String(localized: "On the printer as \(result.file.path). Start it from the printer, or use Print.", table: "Plate",
                                     comment: "Plate: hand-off after Upload Only; the file's path on the printer")
        } else if let error = store.lastError {
            messages[gcode] = error
        }
    }

    /// The Export connector, writing into the picked folder (Files, an SD card).
    func save(to folder: URL) async {
        guard let gcode = model.result?.gcode else { return }
        guard let data else { messages[gcode] = model.printBlocker; return }
        isWorking = true
        defer { isWorking = false }
        let scoped = folder.startAccessingSecurityScopedResource()
        defer { if scoped { folder.stopAccessingSecurityScopedResource() } }
        do {
            let export = ExportConnection(folder: folder)
            try await export.connect()
            let result = try await export.upload(data, filename: model.gcodeFilename)
            messages[gcode] = String(localized: "Saved as \(result.file.path) in \(folder.lastPathComponent).", table: "Plate",
                                     comment: "Plate: hand-off after saving; the file's name, then the folder")
        } catch {
            messages[gcode] = error.localizedDescription
        }
    }
}
