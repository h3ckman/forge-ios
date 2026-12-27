// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import PrinterKit
import SwiftUI

/// Where a finished slice goes, a page of the inspector: the file and its summary, the G-code
/// check, the saved printer with Print (which pushes Before Printing, whose Start Print is the
/// only thing that starts a print: forge D-17, D-39) and Upload Only, then Export G-code, which
/// names the printer the file was made for. A stale slice or a failed check blocks them all, with its reason.
struct PlateHandOffView: View {
    let handOff: PlateHandOff
    @State private var choosingFolder = false

    private var model: WorkspaceModel { handOff.model }
    private var store: PrinterStore { handOff.store }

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
            if let status = handOff.status {
                Section { Text(status).foregroundStyle(.secondary) }
                    .accessibilityIdentifier("plate.hand-off.status")
            }
        }
        .navigationTitle(model.printer == nil
                         ? Text("Export", tableName: "Plate", comment: "Plate: hand-off title with no printer")
                         : Text("Print", tableName: "Plate", comment: "Plate: hand-off title"))
        .navigationBarTitleDisplayMode(.inline)
        .disabled(handOff.isWorking)
        .fileImporter(isPresented: $choosingFolder, allowedContentTypes: [.folder]) { result in
            if case .success(let folder) = result { Task { await handOff.save(to: folder) } }
        }
    }

    // MARK: Printer

    /// Print alone under the printer, its filled button standing on the page; Upload Only, when
    /// the printer takes files, in a section of its own below. The note about checking the
    /// printer goes under whichever comes last.
    @ViewBuilder
    private func printerSection(_ printer: PrinterRecord) -> some View {
        let uploads = store.link == .connected && store.can(.fileUploading) && handOff.data != nil
        Section {
            switch store.link {
            case .connected:
                if store.canUploadAndPrint, handOff.data != nil {
                    Button {
                        handOff.showBeforePrinting()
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
                Button { Task { await handOff.upload() } } label: {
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

    // MARK: Export

    /// Under Export: the G-code is right only for the printer it was made for.
    static func exportNote(for result: SliceResult?) -> String {
        guard let printer = result?.provenance?.profiles.printerName else {
            return String(localized: "Check that this file was made for your printer before you copy it to an SD card or USB stick.", table: "Plate",
                          comment: "Plate: hand-off, under Export G-code when the slicer doesn't say which printer the file is for")
        }
        return String(localized: "Made for \(printer). Copy the file to its SD card or USB stick.", table: "Plate",
                      comment: "Plate: hand-off, under Export G-code; the printer, as the slicer names it")
    }

    private var exportSection: some View {
        Section {
            if let gcode = model.result?.gcode {
                ShareLink(item: handOff.shareable ?? gcode, preview: SharePreview(model.gcodeFilename)) {
                    Label { Text("Share…", tableName: "Plate", comment: "Plate: hand-off, shares the G-code") }
                        icon: { Image(systemName: "square.and.arrow.up") }
                }
                .disabled(handOff.shareable == nil)
            }
            Button { choosingFolder = true } label: {
                Label { Text("Save to Files or SD Card…", tableName: "Plate", comment: "Plate: hand-off, saves the G-code into a chosen folder") }
                    icon: { Image(systemName: "sdcard") }
            }
            .disabled(handOff.data == nil)
            .accessibilityIdentifier("plate.hand-off.save")
        } header: {
            Text("Export G-code", tableName: "Plate", comment: "Plate: hand-off section, saves or shares the file")
        } footer: {
            Text(Self.exportNote(for: model.result))
        }
    }
}
