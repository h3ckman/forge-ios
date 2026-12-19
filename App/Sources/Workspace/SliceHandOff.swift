// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import UniformTypeIdentifiers
import ForgeUI
import PrinterKit

/// Where a finished slice goes: the saved printer through the preflight and Upload and print
/// (forge D-17, D-39), or Export for any printer (share, Files, an SD card). Nothing here
/// starts a print except the preflight's Start button. A page in the Workspace's inspector.
struct SliceHandOffView: View {
    let model: WorkspaceModel
    @State private var store = PrinterStore()
    @State private var data: Data?
    @State private var choosingFolder = false
    @State private var status: String?
    @State private var working = false
    @State private var preflight: PreflightRoute?
    @AppStorage(OverhaulSwitch.rebuilt.rawValue) private var rebuilt = false

    var body: some View {
        Form {
            if let result = model.result {
                Section {
                    LabeledContent("File", value: model.gcodeFilename)
                    SliceSummary(.init(printTime: .seconds(result.duration), filamentGrams: result.filamentGrams,
                                       filamentMeters: result.filamentMeters, layers: result.layers, slicer: result.slicer,
                                       slicerVersion: result.slicerVersion))
                }
            }
            if let blocker = model.printBlocker {
                Section {
                    Label(blocker, systemImage: "exclamationmark.triangle").foregroundStyle(Tokens.Color.Status.warning)
                }
            } else {
                if let check = model.check, !check.findings.isEmpty {
                    Section("G-code check") {
                        ForEach(check.findings) { FindingRow(finding: $0) }
                    }
                }
                if let printer = model.printer {
                    printerSection(printer)
                }
                exportSection
            }
            if let status {
                Section { Text(status).foregroundStyle(.secondary) }
            }
        }
        .navigationTitle(model.printer == nil ? "Export" : "Print")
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
        .navigationDestination(item: $preflight) { route in
            PreflightView(store: store, record: model.printer, filename: route.filename, data: route.data,
                          requirements: route.requirements) { result in
                status = String(localized: "Printing \(result.file.path) on \(model.printer?.name ?? store.printerName).")
            }
        }
    }

    // MARK: Printer

    @ViewBuilder private func printerSection(_ printer: PrinterRecord) -> some View {
        // A printer reached by export only has nothing to add to the Export section below.
        if !store.isExportOnly {
            Section {
                switch store.link {
                case .connected:
                    if store.canUploadAndPrint, let data, rebuilt {
                        // The inspector's stack has a typed path, which takes only its own pages,
                        // so the preflight is pushed by `navigationDestination(item:)`.
                        Button("Upload and Print…", systemImage: "play.fill") {
                            preflight = PreflightRoute(filename: model.gcodeFilename, data: data, requirements: requirements)
                        }
                        .accessibilityIdentifier("hand-off.preflight")
                    } else if store.canUploadAndPrint, let data {
                        NavigationLink {
                            PreflightSheet(store: store, record: printer, filename: model.gcodeFilename, data: data,
                                           requirements: requirements) { result in
                                status = String(localized: "Printing \(result.file.path) on \(printer.name).")
                            }
                        } label: {
                            Label("Upload and print…", systemImage: "play.fill")
                        }
                    }
                    if store.can(.fileUploading), !store.isExportOnly, data != nil {
                        Button("Upload without starting", systemImage: "arrow.up.doc") { Task { await upload() } }
                    }
                case .failed(let message):
                    Label(message, systemImage: "wifi.exclamationmark").foregroundStyle(Tokens.Color.Status.warning)
                    Button("Try again", systemImage: "arrow.clockwise") { store.retry() }
                default:
                    LabeledContent("Connecting…") { ProgressView() }
                }
            } header: {
                Text(printer.name)
            } footer: {
                Text("You'll check the printer before anything starts.")
            }
        }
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
            status = String(localized: "On the printer as \(result.file.path). Start it from the printer, or use Upload and print.")
        } else if let error = store.lastError {
            status = error
        }
    }

    // MARK: Export

    @ViewBuilder private var exportSection: some View {
        Section {
            if let url = model.result?.gcode {
                ShareLink(item: url, preview: SharePreview(model.gcodeFilename)) {
                    Label("Share…", systemImage: "square.and.arrow.up")
                }
            }
            Button("Save to Files or SD card…", systemImage: "sdcard") { choosingFolder = true }
                .disabled(data == nil)
        } header: {
            Text("Export")
        } footer: {
            Text("Works with any printer: copy the file to its SD card or USB stick.")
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
            status = String(localized: "Saved as \(result.file.path) in \(folder.lastPathComponent).")
        } catch {
            status = error.localizedDescription
        }
    }
}
