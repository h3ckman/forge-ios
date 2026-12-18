// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import PrinterKit
import SwiftUI

/// Settings › Printers: the saved printers (forge D-39), which one the Printer tab shows, and
/// adding one, after the Gallery's Add Printer and Settings scenes. A row opens the printer's
/// settings sheet; swiping it away asks first (UI-21). With none, the page offers Add Printer.
struct PrintersView: View {
    let library: PrinterLibrary
    var discovery: any PrinterDiscovery = BonjourPrinterDiscovery()
    @Environment(PrinterStore.self) private var store
    @State private var adding = false
    @State private var editing: PrinterRecord?
    @State private var confirmingForget = false
    @State private var forgetting: PrinterRecord?
    @Namespace private var zoom

    var body: some View {
        List {
            if !library.records.isEmpty {
                Section {
                    ForEach(library.records) { record in
                        Button { editing = record } label: {
                            PrinterRowView(record: record, status: status(of: record))
                        }
                        // A row that opens a sheet reads as the thing, not as a link (Settings' account rows).
                        .tint(.primary)
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button("Forget", systemImage: "trash", role: .destructive) {
                                forgetting = record
                                confirmingForget = true
                            }
                        }
                        .accessibilityIdentifier("printers.row")
                    }
                }

                Section {
                    Picker("In the Printer Tab", selection: Binding { library.selected?.id } set: { library.select($0) }) {
                        ForEach(library.records) { Text($0.name).tag(Optional($0.id)) }
                        Text("No Printer (Export Only)").tag(UUID?.none)
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                    .accessibilityIdentifier("printers.in-tab")
                } header: {
                    Text("In the Printer Tab")
                } footer: {
                    Text("With no printer, the Printer tab saves G-code to Files or an SD card, or shares it.")
                }
            }
        }
        .overlay {
            if library.records.isEmpty {
                ContentUnavailableView {
                    Label("No Printers", systemImage: "printer")
                } description: {
                    Text("Add a printer on your network, or one you send files to yourself.")
                } actions: {
                    Button("Add Printer", systemImage: "plus") { adding = true }
                        .actionButton(.primary)
                        .accessibilityIdentifier("printers.empty.add")
                }
            }
        }
        .navigationTitle("Printers")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Add Printer", systemImage: "plus") { adding = true }
                    .accessibilityIdentifier("printers.add")
            }
            .zoomSource(id: "add", in: zoom)
        }
        .confirmationDialog(Text(forgetTitle), isPresented: $confirmingForget, titleVisibility: .visible,
                            presenting: forgetting) { record in
            Button("Forget Printer", role: .destructive) { library.remove(record.id) }
        } message: { _ in
            Text("Thingforge removes its settings and API key. Nothing changes on the printer.")
        }
        .sheet(isPresented: $adding) {
            AddPrinterSheetView(library: library, discovery: discovery)
                .zoomTransition(from: "add", in: zoom)
        }
        .sheet(item: $editing) { record in
            PrinterSettingsSheetView(library: library, record: record)
        }
    }

    private var forgetTitle: String {
        String(localized: "Forget \(forgetting?.name ?? "")?")
    }

    /// The state of the printer the Printer tab is connected to; nil for the others.
    private func status(of record: PrinterRecord) -> PrinterDashboardStatus? {
        guard store.currentTarget?.id == record.id else { return nil }
        return PrinterDashboardStatus(store: store, printerName: record.name)
    }
}
