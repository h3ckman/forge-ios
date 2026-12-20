// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import PrinterKit
import SwiftUI

/// Where a finished slice goes, a page of the inspector: the file and its summary, the G-code
/// check, the saved printer with Print (which pushes Before Printing, whose Start Print is the
/// only thing that starts a print: forge D-17, D-39) and Upload Only, then Export G-code for any
/// printer. A stale slice or a failed check blocks them all, with its reason.
struct PlateHandOffView: View {
    let model: WorkspaceModel
    @State private var store: PrinterStore
    @State private var data: Data?
    @State private var choosingFolder = false
    @State private var status: String?
    @State private var working = false
    @State private var preflight: PreflightRoute?

    /// `store` is the page's own connection; a test passes one already connected to the plate's
    /// printer, which `connect(to:)` then leaves in place.
    init(model: WorkspaceModel, store: PrinterStore = PrinterStore()) {
        self.model = model
        _store = State(initialValue: store)
    }

    var body: some View {
        Form {
            if let result = model.result {
                Section {
                    LabeledContent {
                        Text(model.gcodeFilename)
                    } label: {
                        Text("File", tableName: "Plate", comment: "Plate: hand-off, the G-code file's name")
                    }
                    SliceSummary(.init(printTime: .seconds(result.duration), filamentGrams: result.filamentGrams,
                                       filamentMeters: result.filamentMeters, layers: result.layers, slicer: result.slicer,
                                       slicerVersion: result.slicerVersion))
                }
            }
            if let blocker = model.printBlocker {
                Section {
                    Label { Text(blocker) } icon: { Image(systemName: "exclamationmark.triangle") }
                        .foregroundStyle(Tokens.Color.Status.warning)
                }
                .accessibilityIdentifier("plate.hand-off.blocked")
            } else {
                if let check = model.check, !check.findings.isEmpty {
                    Section {
                        ForEach(check.findings) { PlateSettingsFormView.findingRow($0) }
                    } header: {
                        Text("G-code Check", tableName: "Plate", comment: "Plate: hand-off, what the G-code check found")
                    }
                }
                if let printer = model.printer, !store.isExportOnly {
                    printerSection(printer)
                }
                exportSection
            }
            if let status {
                Section { Text(status).foregroundStyle(.secondary) }
                    .accessibilityIdentifier("plate.hand-off.status")
            }
        }
        .navigationTitle(model.printer == nil
                         ? Text("Export", tableName: "Plate", comment: "Plate: hand-off title with no printer")
                         : Text("Print", tableName: "Plate", comment: "Plate: hand-off title"))
        .navigationBarTitleDisplayMode(.inline)
        .disabled(working)
        .task {
            guard model.printBlocker == nil, let url = model.result?.gcode else { return }
            data = try? await Task.detached { try Data(contentsOf: url) }.value
            if let printer = model.printer { store.connect(to: printer) }
        }
        .onDisappear { Task { await store.disconnect() } }
        .fileImporter(isPresented: $choosingFolder, allowedContentTypes: [.folder]) { result in
            if case .success(let folder) = result { Task { await save(to: folder) } }
        }
        // The inspector's stack has a typed path, which takes only its own pages.
        .navigationDestination(item: $preflight) { route in
            PreflightView(store: store, record: model.printer, filename: route.filename, data: route.data,
                          requirements: route.requirements) { result in
                status = String(localized: "Printing \(result.file.path) on \(model.printer?.name ?? store.printerName).", table: "Plate",
                                comment: "Plate: hand-off after Start Print; the file's path on the printer, then the printer")
            }
        }
    }

    // MARK: Printer

    /// Print alone under the printer, its filled button standing on the page; Upload Only, when
    /// the printer takes files, in a section of its own below. The note about checking the
    /// printer goes under whichever comes last.
    @ViewBuilder
    private func printerSection(_ printer: PrinterRecord) -> some View {
        let uploads = store.link == .connected && store.can(.fileUploading) && data != nil
        Section {
            switch store.link {
            case .connected:
                if store.canUploadAndPrint, let data {
                    Button {
                        preflight = PreflightRoute(filename: model.gcodeFilename, data: data, requirements: requirements)
                    } label: {
                        Label { Text("Print", tableName: "Plate", comment: "Plate: hand-off, opens Before Printing") } icon: { Image(systemName: "printer") }
                    }
                    .actionButton(.primary, fillsWidth: true)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                    .accessibilityIdentifier("plate.hand-off.print")
                } else if !store.canUploadAndPrint {
                    Text("\(printer.name) can't start prints from Thingforge. Use Export G-code below.", tableName: "Plate",
                         comment: "Plate: hand-off, the printer's connector can't upload and print")
                        .foregroundStyle(.secondary)
                }
            case .failed(let message):
                Label { Text(message) } icon: { Image(systemName: "wifi.exclamationmark") }
                    .foregroundStyle(Tokens.Color.Status.warning)
                Button { store.retry() } label: {
                    Label { Text("Try Again", tableName: "Plate", comment: "Plate: hand-off, connects to the printer again") }
                        icon: { Image(systemName: "arrow.clockwise") }
                }
            default:
                LabeledContent {
                    ProgressView()
                } label: {
                    Text("Connecting…", tableName: "Plate", comment: "Plate: hand-off, while the printer connects")
                }
            }
        } header: {
            Label { Text(printer.name) } icon: { IdentityBadge(printer.touch, size: .small) }
        } footer: {
            if !uploads { checkFirstNote }
        }
        if uploads {
            Section {
                Button { Task { await upload() } } label: {
                    Label { Text("Upload Only", tableName: "Plate", comment: "Plate: hand-off, puts the file on the printer without starting it") }
                        icon: { Image(systemName: "arrow.up.doc") }
                }
                .accessibilityIdentifier("plate.hand-off.upload")
            } footer: {
                checkFirstNote
            }
        }
    }

    private var checkFirstNote: some View {
        Text("You'll check the printer before anything starts.", tableName: "Plate", comment: "Plate: hand-off, under the printer")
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

    private func upload() async {
        guard let data else { return }
        working = true
        defer { working = false }
        if let result = await store.send(data, filename: model.gcodeFilename) {
            status = String(localized: "On the printer as \(result.file.path). Start it from the printer, or use Print.", table: "Plate",
                            comment: "Plate: hand-off after Upload Only; the file's path on the printer")
        } else if let error = store.lastError {
            status = error
        }
    }

    // MARK: Export

    private var exportSection: some View {
        Section {
            if let url = model.result?.gcode {
                ShareLink(item: url, preview: SharePreview(model.gcodeFilename)) {
                    Label { Text("Share…", tableName: "Plate", comment: "Plate: hand-off, shares the G-code") }
                        icon: { Image(systemName: "square.and.arrow.up") }
                }
            }
            Button { choosingFolder = true } label: {
                Label { Text("Save to Files or SD Card…", tableName: "Plate", comment: "Plate: hand-off, saves the G-code into a chosen folder") }
                    icon: { Image(systemName: "sdcard") }
            }
            .disabled(data == nil)
            .accessibilityIdentifier("plate.hand-off.save")
        } header: {
            Text("Export G-code", tableName: "Plate", comment: "Plate: hand-off section for any printer")
        } footer: {
            Text("Works with any printer: copy the file to its SD card or USB stick.", tableName: "Plate", comment: "Plate: hand-off, under Export G-code")
        }
    }

    /// The Export connector, writing into the picked folder (Files, an SD card).
    private func save(to folder: URL) async {
        guard let data else { return }
        working = true
        defer { working = false }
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
