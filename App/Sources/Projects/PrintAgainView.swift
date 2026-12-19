// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import ForgeUI
import PrinterKit
import ProjectFormat
import ProjectStore

/// Print Again from a project page: the saved printer through the preflight (forge D-17,
/// D-39) when it can start prints, otherwise Export (share, Files, an SD card). Only the
/// preflight's Start button starts a print.
struct PrintAgainView: View {
    let file: ProjectFile
    let location: ProjectLocation
    var printer: PrinterRecord? = PrinterLibrary.shared.selected
    @State private var store = PrinterStore()
    @State private var staged: URL?
    @State private var data: Data?
    @State private var loadError: String?
    @State private var choosingFolder = false
    @State private var status: String?
    @State private var working = false
    @State private var preflight: PreflightRoute?
    @AppStorage(OverhaulSwitch.rebuilt.rawValue) private var rebuilt = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Form {
            Section {
                LabeledContent("File", value: file.name)
                if data == nil, loadError == nil {
                    LabeledContent(file.isInCloudOnly ? "Downloading from iCloud…" : "Reading…") { ProgressView() }
                }
                if let loadError {
                    Label(loadError, systemImage: "exclamationmark.triangle").foregroundStyle(Tokens.Color.Status.warning)
                }
            }
            if let printer, !store.isExportOnly, data != nil {
                printerSection(printer)
            }
            if data != nil { exportSection }
            if let status {
                Section { Text(status).foregroundStyle(.secondary) }
            }
        }
        .navigationTitle(canPrint ? "Print Again" : "Export")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
        }
        .disabled(working)
        .task { await load() }
        .onDisappear { Task { await store.disconnect() } }
        .fileImporter(isPresented: $choosingFolder, allowedContentTypes: [.folder]) { result in
            if case .success(let folder) = result { Task { await save(to: folder) } }
        }
        .navigationDestination(item: $preflight) { route in
            PreflightView(store: store, record: printer, filename: route.filename, data: route.data,
                          requirements: route.requirements) { result in
                status = String(localized: "Printing \(result.file.path) on \(printer?.name ?? store.printerName).")
            }
        }
    }

    private var canPrint: Bool { printer != nil && !store.isExportOnly && store.canUploadAndPrint }

    /// Reads the file (iCloud downloads it first) into a staging copy that can be shared.
    private func load() async {
        if let printer { store.connect(to: printer) }
        do {
            let bytes = try await FolderAccess.read(file.url, in: location) { try Data(contentsOf: $0) }
            let copy = ExportStaging.folder.appendingPathComponent(file.name)
            try? FileManager.default.removeItem(at: copy)
            try bytes.write(to: copy)
            staged = copy
            data = bytes
        } catch {
            loadError = error.localizedDescription
        }
    }

    @ViewBuilder private func printerSection(_ printer: PrinterRecord) -> some View {
        Section {
            switch store.link {
            case .connected:
                if store.canUploadAndPrint, let data, let staged, rebuilt {
                    Button("Upload and Print…", systemImage: "play.fill") {
                        preflight = PreflightRoute(filename: file.name, data: data, requirements: PrintRequirements(gcodeAt: staged))
                    }
                    .accessibilityIdentifier("print-again.preflight")
                } else if store.canUploadAndPrint, let data, let staged {
                    NavigationLink {
                        PreflightSheet(store: store, record: printer, filename: file.name, data: data,
                                       requirements: PrintRequirements(gcodeAt: staged)) { result in
                            status = String(localized: "Printing \(result.file.path) on \(printer.name).")
                        }
                    } label: {
                        Label("Upload and print…", systemImage: "play.fill")
                    }
                } else {
                    Text("\(printer.name) can't start prints from Thingforge. Use Export below.")
                        .foregroundStyle(.secondary)
                }
            case .failed(let message):
                Label(message, systemImage: "wifi.exclamationmark").foregroundStyle(Tokens.Color.Status.warning)
                Button("Try Again", systemImage: "arrow.clockwise") { store.retry() }
            default:
                LabeledContent("Connecting…") { ProgressView() }
            }
        } header: {
            Text(printer.name)
        } footer: {
            Text("You'll check the printer before anything starts.")
        }
    }

    @ViewBuilder private var exportSection: some View {
        Section {
            if let staged {
                ShareLink(item: staged, preview: SharePreview(file.name)) {
                    Label("Share…", systemImage: "square.and.arrow.up")
                }
            }
            Button("Save to Files or SD card…", systemImage: "sdcard") { choosingFolder = true }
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
            let result = try await export.upload(data, filename: file.name)
            status = String(localized: "Saved as \(result.file.path) in \(folder.lastPathComponent).")
        } catch {
            status = error.localizedDescription
        }
    }
}
