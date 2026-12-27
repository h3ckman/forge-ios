// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import GCodeKit
import GCodeKitUI
import PrinterKit
import SwiftUI

/// A G-code file opened from Library or handed over by another app, as a reader: the toolpath
/// full bleed on the dark canvas, Color By, the Key and the overflow in the bar, the layer in a
/// capsule under it, the scrubber at the bottom, and Print… (Before Printing) or Export….
struct GCodeViewerView: View {
    let file: OpenedGCode
    let printers: PrinterLibrary
    /// Previews and tests start from a state instead of reading the file.
    var initialState: GCodeLoadState?
    @State private var state: GCodeLoadState = .loading
    @State private var attempt = 0
    @State private var layers = 0...0
    @State private var move: Int?
    @State private var options = GCodePreview.Options()
    @State private var showsMoves = false
    @State private var layerAlone = false
    @State private var showingKey = false
    @State private var store = PrinterStore()
    @State private var preflight: PreflightRoute?
    @State private var choosingFolder = false
    @State private var status: String?
    @State private var printError: String?
    /// What Share hands over: the file, or a copy of a Library file.
    @State private var shareable: URL?
    /// The printer the file was made for, when that's known.
    @State private var madeFor: String?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    private var printer: PrinterRecord? { printers.selected }
    private var canPrint: Bool {
        printer != nil && !store.isExportOnly && store.link == .connected && store.canUploadAndPrint
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ForgeGCodePalette.canvasBackground.ignoresSafeArea()
                content
            }
            .overlay(alignment: .top) {
                if let status {
                    InstructionCapsule(Text(status), systemImage: "checkmark.circle")
                        .padding(Tokens.Spacing.m)
                        .onTapGesture { self.status = nil }
                        .task(id: status) {
                            try? await Task.sleep(for: .seconds(4))
                            self.status = nil
                        }
                        .accessibilityIdentifier("gcode.status")
                }
            }
            .navigationTitle(file.name)
            .navigationSubtitle(subtitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .navigationDestination(item: $preflight) { route in
                PreflightView(store: store, record: printer, filename: route.filename, data: route.data,
                              requirements: route.requirements, madeFor: madeFor) { result in
                    status = String(localized: "Printing \(result.file.path) on \(printer?.name ?? store.printerName).", table: "Plate",
                                    comment: "G-code viewer after Start Print; the file's path on the printer, then the printer")
                }
            }
            .fileImporter(isPresented: $choosingFolder, allowedContentTypes: [.folder]) { result in
                if case .success(let folder) = result { Task { await save(to: folder) } }
            }
            .alert(LocalizedStringResource("Can't Use This G-code", table: "Plate", comment: "G-code viewer: reading the file for Print or Export failed"),
                   item: $printError) { _ in
                Button(role: .cancel) {}
            } message: { message in
                Text(message)
            }
        }
        .environment(\.colorScheme, .dark)
        .task(id: attempt) { await load() }
        .task(id: printer?.id) { if let printer { store.connect(to: printer) } }
        .onDisappear { Task { await store.disconnect() } }
    }

    // MARK: Content

    @ViewBuilder private var content: some View {
        switch state {
        case .loading:
            ProgressView {
                Text("Reading the G-code…", tableName: "Plate", comment: "G-code viewer: while the file is read")
            }
            .accessibilityIdentifier("gcode.loading")
        case .loaded(let document):
            GCodePreview(document: document, layers: $layers, move: $move, options: $options)
                .gcodePreviewControls(.hidden)
                .gcodePreviewPalette(ForgeGCodePalette.dark)
                .ignoresSafeArea(edges: .bottom)
                .overlay(alignment: .topTrailing) {
                    if !document.layers.isEmpty {
                        InstructionCapsule(layerWords(document))
                            .contentTransition(.numericText())
                            .padding(Tokens.Spacing.m)
                            .accessibilityHidden(true)
                    }
                }
                .safeAreaInset(edge: .bottom) {
                    if !document.layers.isEmpty {
                        GCodeLayerControlsView(document: document, layers: $layers, move: $move, showsMoves: $showsMoves,
                                               layerAlone: layerAlone)
                            .padding(.horizontal, Tokens.Spacing.l)
                            .padding(.bottom, Tokens.Spacing.s)
                    }
                }
                .popover(isPresented: $showingKey) {
                    GCodeColorKeyView(coloring: options.coloring, palette: ForgeGCodePalette.dark,
                                      filamentColors: document.metadata.filamentColors, showsTravelMoves: options.showsTravelMoves)
                }
                .accessibilityIdentifier("gcode.preview")
        case .failed(let message):
            ContentUnavailableView {
                Label {
                    Text("Can't Show This G-code", tableName: "Plate", comment: "G-code viewer: the file couldn't be read")
                } icon: {
                    Image(systemName: "exclamationmark.triangle")
                }
            } description: {
                Text(message)
            } actions: {
                Button { attempt += 1 } label: {
                    Text("Try Again", tableName: "Plate", comment: "G-code viewer: reads the file again")
                }
                .actionButton(.secondary)
            }
            .accessibilityIdentifier("gcode.failed")
        }
    }

    private var document: GCodeDocument? { if case .loaded(let document) = state { document } else { nil } }

    /// "1 h 12 min · 14.2 g": what the slicer wrote about time and filament.
    private var subtitle: Text {
        guard let document, let first = GCodeFacts.lines(document.metadata).first else { return Text(verbatim: "") }
        return Text(first)
    }

    /// "Layer 120 of 340"
    private func layerWords(_ document: GCodeDocument) -> Text {
        let top = min(layers.upperBound, document.layers.count - 1) + 1
        return Text("Layer \(top) of \(document.layers.count)", tableName: "Plate", comment: "G-code viewer: the top layer shown, then all")
    }

    // MARK: Toolbar

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button(role: .close) { dismiss() }
                .accessibilityIdentifier("gcode.close")
        }
        if document != nil {
            if !typeSize.isAccessibilitySize {
                ToolbarItemGroup(placement: .primaryAction) {
                    colorByMenu
                    keyButton
                }
            }
            // Not a `.secondaryAction` group: iOS drops a section's title from one.
            ToolbarOverflowMenu {
                if typeSize.isAccessibilitySize {
                    colorByMenu
                    keyButton
                }
                Toggle(isOn: $options.showsTravelMoves) {
                    Label { Text("Travel Moves", tableName: "Plate", comment: "G-code viewer: draws the moves without extruding") }
                        icon: { Image(systemName: "point.topleft.down.to.point.bottomright.curvepath.fill") }
                }
                Toggle(isOn: $layerAlone) {
                    Label { Text("Show Layer Alone", tableName: "Plate", comment: "G-code viewer: hides the layers under the top one") }
                        icon: { Image(systemName: "square.3.layers.3d.top.filled") }
                }
                if shareable != nil {
                    Section { shareLink } header: { Text(MadeForText.exportNote(madeFor)) }
                }
            }
            ToolbarSpacer(.flexible, placement: .bottomBar)
            ToolbarItem(placement: .bottomBar) { handOff }
        }
    }

    private var colorByMenu: some View {
        Menu {
            Picker(selection: $options.coloring) {
                ForEach(GCodePreview.Coloring.allCases, id: \.self) { coloring in
                    Text(coloring.localizedName).tag(coloring)
                }
            } label: {
                Text("Color By", tableName: "Plate", comment: "G-code viewer: what the colors show")
            }
            .pickerStyle(.inline)
        } label: {
            Label { Text("Color By", tableName: "Plate", comment: "G-code viewer: what the colors show") }
                icon: { Image(systemName: "paintpalette") }
        }
        .accessibilityIdentifier("gcode.color-by")
    }

    private var keyButton: some View {
        Button { showingKey = true } label: {
            Label { Text("Key", tableName: "Plate", comment: "G-code viewer: what the colors mean") }
                icon: { Image(systemName: "list.bullet.rectangle") }
        }
        .accessibilityIdentifier("gcode.key")
    }

    @ViewBuilder private var shareLink: some View {
        if let shareable {
            ShareLink(item: shareable) {
                Label { Text("Share…", tableName: "Plate", comment: "G-code viewer: shares the file") }
                    icon: { Image(systemName: "square.and.arrow.up") }
            }
        }
    }

    /// Print… pushes Before Printing when the printer can take the file; otherwise Export….
    @ViewBuilder private var handOff: some View {
        if canPrint {
            Button { Task { await print() } } label: {
                Text("Print…", tableName: "Plate", comment: "G-code viewer: opens Before Printing")
            }
            .prominentButton(.glass)
            .accessibilityIdentifier("gcode.print")
        } else {
            Menu {
                Section {
                    shareLink
                    Button { choosingFolder = true } label: {
                        Label { Text("Save to Files or SD Card…", tableName: "Plate", comment: "G-code viewer: saves a copy into a chosen folder") }
                            icon: { Image(systemName: "sdcard") }
                    }
                } header: {
                    Text(MadeForText.exportNote(madeFor))
                }
            } label: {
                Text("Export…", tableName: "Plate", comment: "G-code viewer: share the file or save it")
            }
            .menuStyle(.button)
            .prominentButton(.glass)
            .accessibilityIdentifier("gcode.export")
        }
    }

    // MARK: Work

    private func load() async {
        if let initialState, attempt == 0 {
            state = initialState
        } else {
            state = .loading
            state = await GCodeLoadState.load(file)
        }
        guard let document else { return }
        layers = 0...max(document.layers.count - 1, 0)
        if shareable == nil { shareable = try? await GCodeLoadState.shareable(file) }
        madeFor = await GCodeLoadState.madeFor(file)
    }

    private func print() async {
        do {
            let printable = try await GCodeLoadState.printable(file)
            preflight = PreflightRoute(filename: file.name, data: printable.data, requirements: printable.requirements)
        } catch {
            printError = error.localizedDescription
        }
    }

    /// The Export connector, writing a copy into the picked folder (Files, an SD card).
    private func save(to folder: URL) async {
        do {
            let printable = try await GCodeLoadState.printable(file)
            let scoped = folder.startAccessingSecurityScopedResource()
            defer { if scoped { folder.stopAccessingSecurityScopedResource() } }
            let export = ExportConnection(folder: folder)
            try await export.connect()
            let result = try await export.upload(printable.data, filename: file.name)
            status = String(localized: "Saved as \(result.file.path) in \(folder.lastPathComponent).", table: "Plate",
                            comment: "G-code viewer after saving; the file's name, then the folder")
        } catch {
            printError = error.localizedDescription
        }
    }
}
