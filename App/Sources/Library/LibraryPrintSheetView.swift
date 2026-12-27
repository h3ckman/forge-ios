// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import PrinterKit
import ProjectFormat
import ProjectStore
import SwiftUI

/// Print… for a G-code file in Library (`kit.task-sheet`, built by hand so Print… fills as soon
/// as it can): the file, the saved printer, and Export, which names the
/// printer the file was made for. Print… pushes Before
/// Printing, whose Start Print is the only thing that starts a print (forge D-17, D-39). The
/// file is read into a staging copy (an iCloud file downloads first); nothing in Library changes.
struct LibraryPrintSheetView: View {
    let file: ProjectFile
    /// What the file is called as it leaves the app (`ProjectsStore.leavingName(of:)`).
    let name: String
    let location: ProjectLocation
    let printers: PrinterLibrary
    @State private var store: PrinterStore
    @State private var staged: URL?
    @State private var data: Data?
    /// The printer the file was made for, from its slice record.
    @State private var madeFor: String?
    @State private var loadError: String?
    @State private var attempt = 0
    @State private var choosingFolder = false
    @State private var status: String?
    @State private var working = false
    @State private var preflight: PreflightRoute?
    @Environment(\.dismiss) private var dismiss

    /// `store` is the sheet's own connection; a test passes one already connected to the
    /// selected printer, which `connect(to:)` then leaves in place.
    init(file: ProjectFile, name: String, location: ProjectLocation, printers: PrinterLibrary, store: PrinterStore = PrinterStore()) {
        self.file = file
        self.name = name
        self.location = location
        self.printers = printers
        _store = State(initialValue: store)
    }

    private var printer: PrinterRecord? { printers.selected }
    private var canPrint: Bool { printer != nil && !store.isExportOnly && store.canUploadAndPrint }

    var body: some View {
        NavigationStack {
            Form {
                fileSection
                if let printer, !store.isExportOnly, data != nil { printerSection(printer) }
                if data != nil { exportSection }
                if let status {
                    Section { Text(status).foregroundStyle(.secondary) }
                        .accessibilityIdentifier("library.print.status")
                }
            }
            .navigationTitle(canPrint ? Text("Print", tableName: "Library", comment: "Print sheet: title when the printer can print")
                                      : Text("Export", tableName: "Library", comment: "Print sheet: title when the file can only be exported"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { dismiss() }
                }
            }
            .stickyBar(.bottom) {
                if canPrint, data != nil, store.link == .connected {
                    printBar
                }
            }
            .disabled(working)
            .navigationDestination(item: $preflight) { route in
                PreflightView(store: store, record: printer, filename: route.filename, data: route.data,
                              requirements: route.requirements) { result in
                    status = String(localized: "Printing \(result.file.path) on \(printer?.name ?? store.printerName).", table: "Library",
                                    comment: "Print sheet: after Start Print; the file's path on the printer, then the printer")
                }
            }
        }
        .interactiveDismissDisabled(working)
        .task(id: attempt) { await load() }
        .onDisappear { Task { await store.disconnect() } }
        .fileImporter(isPresented: $choosingFolder, allowedContentTypes: [.folder]) { result in
            if case .success(let folder) = result { Task { await save(to: folder) } }
        }
    }

    private var fileSection: some View {
        Section {
            LabeledContent {
                Text(name)
            } label: {
                Text("File", tableName: "Library", comment: "Print sheet: the G-code file's row")
            }
            if data == nil, loadError == nil {
                LabeledContent {
                    ProgressView()
                } label: {
                    file.isInCloudOnly
                        ? Text("Downloading from iCloud…", tableName: "Library", comment: "Print sheet: while an iCloud file downloads")
                        : Text("Reading…", tableName: "Library", comment: "Print sheet: while the file is read")
                }
            }
            if let loadError {
                Label {
                    Text(loadError)
                } icon: {
                    Image(systemName: "exclamationmark.triangle").foregroundStyle(Tokens.Color.Status.warning)
                }
                Button {
                    self.loadError = nil
                    attempt += 1
                } label: {
                    Label { Text("Try Again", tableName: "Library", comment: "Print sheet: reads the file again") } icon: { Image(systemName: "arrow.clockwise") }
                }
            }
        }
    }

    private func printerSection(_ printer: PrinterRecord) -> some View {
        Section {
            switch store.link {
            case .connected:
                if !store.canUploadAndPrint {
                    Text("\(printer.name) can't start prints from Thingforge. Use Export below.", tableName: "Library",
                         comment: "Print sheet: the printer's connector can't upload and print")
                        .foregroundStyle(.secondary)
                } else {
                    Label {
                        Text("Connected", tableName: "Library", comment: "Print sheet: the printer is connected and can print")
                    } icon: {
                        Image(systemName: "checkmark.circle").foregroundStyle(Tokens.Color.Status.success)
                    }
                }
            case .failed(let message):
                Label {
                    Text(message)
                } icon: {
                    Image(systemName: "wifi.exclamationmark").foregroundStyle(Tokens.Color.Status.warning)
                }
                Button {
                    store.retry()
                } label: {
                    Label { Text("Try Again", tableName: "Library", comment: "Print sheet: connects to the printer again") } icon: { Image(systemName: "arrow.clockwise") }
                }
            default:
                LabeledContent {
                    ProgressView()
                } label: {
                    Text("Connecting…", tableName: "Library", comment: "Print sheet: while the printer connects")
                }
            }
        } header: {
            Label {
                Text(printer.name)
            } icon: {
                IdentityBadge(printer.touch, size: .small)
            }
        } footer: {
            Text("You'll check the printer before anything starts.", tableName: "Library", comment: "Print sheet: under the printer")
        }
    }

    /// Under Export: the G-code is right only for the printer it was made for.
    static func exportNote(madeFor printer: String?) -> String {
        guard let printer else {
            return String(localized: "Check that this file was made for your printer before you copy it to an SD card or USB stick.", table: "Library",
                          comment: "Print sheet: under Export when nothing says which printer the file is for")
        }
        return String(localized: "Made for \(printer). Copy the file to its SD card or USB stick.", table: "Library",
                      comment: "Print sheet: under Export; the printer, as the slicer names it")
    }

    private var exportSection: some View {
        Section {
            if let staged {
                ShareLink(item: staged, preview: SharePreview(name)) {
                    Label { Text("Share…", tableName: "Library", comment: "Print sheet: shares a copy of the file") } icon: { Image(systemName: "square.and.arrow.up") }
                }
            }
            Button {
                choosingFolder = true
            } label: {
                Label { Text("Save to Files or SD Card…", tableName: "Library", comment: "Print sheet: saves a copy into a chosen folder") } icon: { Image(systemName: "sdcard") }
            }
            .accessibilityIdentifier("library.print.save")
        } header: {
            Text("Export", tableName: "Library", comment: "Print sheet: the section that saves or shares the file")
        } footer: {
            Text(Self.exportNote(madeFor: madeFor))
        }
    }

    private var printBar: some View {
        Button {
            guard let data, let staged else { return }
            preflight = PreflightRoute(filename: name, data: data, requirements: PrintRequirements(gcodeAt: staged))
        } label: {
            Label { Text("Print…", tableName: "Library", comment: "Print sheet: opens Before Printing") } icon: { Image(systemName: "printer") }
        }
        .actionButton(.primary, fillsWidth: true)
        .accessibilityIdentifier("library.print.preflight")
        .padding(.horizontal)
    }

    /// Connects the saved printer and reads the file (iCloud downloads it first) into a staging
    /// copy that can be shared or uploaded.
    private func load() async {
        if let printer, attempt == 0 { store.connect(to: printer) }
        do {
            let bytes = try await FolderAccess.read(file.url, in: location) { try Data(contentsOf: $0) }
            let copy = ExportStaging.folder.appendingPathComponent(name)
            try bytes.write(to: copy, options: .atomic)
            staged = copy
            data = bytes
            // After the file: the record may still have to come from iCloud, and only a note needs it.
            let gcode = file.url
            madeFor = try? await FolderAccess.read(SliceRecord.url(besideGCodeAt: gcode), in: location) { _ in
                SliceRecord.printer(ofGCodeAt: gcode)
            }
        } catch {
            loadError = error.localizedDescription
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
            let result = try await export.upload(data, filename: name)
            status = String(localized: "Saved as \(result.file.path) in \(folder.lastPathComponent).", table: "Library",
                            comment: "Print sheet: after saving a copy; its name, then the folder")
        } catch {
            status = error.localizedDescription
        }
    }
}
