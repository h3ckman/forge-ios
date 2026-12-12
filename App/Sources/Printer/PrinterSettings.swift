// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import UIKit
import ForgeUI
import PrinterKit

/// Settings › Printers: the saved printers (forge D-39), which one the Printer tab shows,
/// and adding one from the network or by hand.
struct PrinterListView: View {
    var library: PrinterLibrary = .shared
    var discovery: any PrinterDiscovery = BonjourPrinterDiscovery()
    @State private var adding = false

    var body: some View {
        List {
            if !library.records.isEmpty {
                Section {
                    ForEach(library.records) { record in
                        NavigationLink {
                            PrinterRecordForm(library: library, record: record, isNew: false)
                        } label: {
                            PrinterRow(record: record)
                        }
                    }
                    .onDelete { offsets in
                        for index in offsets { library.remove(library.records[index].id) }
                    }
                } header: {
                    Text("Saved printers")
                }

                Section {
                    Picker("In the Printer tab", selection: Binding(get: { library.selected?.id }, set: { library.select($0) })) {
                        ForEach(library.records) { Text($0.name).tag(Optional($0.id)) }
                        Text("No printer (export only)").tag(UUID?.none)
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                } header: {
                    Text("In the Printer tab")
                } footer: {
                    Text("With no printer, the Printer tab saves G-code to Files or an SD card, or shares it.")
                }
            }

            Section {
                Button("Add a printer", systemImage: "plus") { adding = true }
            } footer: {
                if library.records.isEmpty {
                    Text("With no printer, the Printer tab saves G-code to Files or an SD card, or shares it.")
                }
            }
        }
        .navigationTitle("Printers")
        .sheet(isPresented: $adding) {
            NavigationStack {
                AddPrinterView(library: library, discovery: discovery) { adding = false }
            }
        }
    }
}

private struct PrinterRow: View {
    let record: PrinterRecord

    var body: some View {
        VStack(alignment: .leading) {
            Text(record.name)
            Text("\(PrinterConnectors.title(record.connection.connector)) · \(PrinterConnectors.displayAddress(record.connection.address))")
                .font(.caption).foregroundStyle(.secondary).lineLimit(1)
        }
    }
}

/// Printers announcing themselves on this network, and adding one by hand. Opening it
/// starts the browse, which is what makes iOS ask for Local Network access.
struct AddPrinterView: View {
    let library: PrinterLibrary
    var discovery: any PrinterDiscovery = BonjourPrinterDiscovery()
    /// Shows Cancel; off where the screen is pushed and Back already leaves it.
    var showsCancel = true
    /// How long to look before explaining why nothing turned up.
    var patience: Duration = .seconds(6)
    let done: () -> Void
    @State private var found: [DiscoveredPrinter] = []
    @State private var access: LocalNetworkAccess = .unknown
    @State private var waitedAWhile = false
    @Environment(\.openURL) private var openURL

    var body: some View {
        List {
            Section {
                if access == .blocked, found.isEmpty {
                    Label {
                        Text("Thingforge needs Local Network access to find printers. If iOS asked, choose Allow. If you chose Don't Allow, turn on Local Network for Thingforge in Settings.")
                    } icon: {
                        Image(systemName: "network.slash").foregroundStyle(Tokens.Color.Status.warning)
                    }
                    Button("Open Settings", systemImage: "gear") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }
                } else if found.isEmpty {
                    HStack(spacing: Tokens.Spacing.m) {
                        ProgressView()
                        Text(waitedAWhile ? "Still looking…" : "Looking for printers on this network…")
                            .foregroundStyle(.secondary)
                    }
                }
                ForEach(found) { printer in
                    if let connector = printer.connector {
                        NavigationLink {
                            PrinterRecordForm(library: library, record: draft(printer, connector), isNew: true, onSaved: done)
                        } label: {
                            FoundRow(printer: printer, note: nil)
                        }
                    } else {
                        FoundRow(printer: printer, note: String(localized: "Thingforge can't talk to this kind of printer yet. Export works with any printer."))
                    }
                }
            } header: {
                Text("On this network")
            } footer: {
                Text("Klipper (Moonraker) and OctoPrint printers announce themselves here.")
            }

            if waitedAWhile, found.isEmpty, access != .blocked {
                NoPrinterFoundSection()
            }

            Section {
                ForEach(PrinterConnectors.offered, id: \.self) { connector in
                    NavigationLink(PrinterConnectors.title(connector)) {
                        PrinterRecordForm(library: library, record: PrinterRecord(name: "", connection: .init(connector: connector, address: "")), isNew: true, onSaved: done)
                    }
                }
            } header: {
                Text("Enter it yourself")
            } footer: {
                Text("For other printers, such as PrusaLink, export the G-code to Files or an SD card.")
            }
        }
        .navigationTitle("Add a printer")
        .toolbar {
            if showsCancel {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel", action: done) }
            }
        }
        .task {
            for await update in discovery.updates() {
                found = update.printers
                access = update.access
            }
        }
        .task {
            try? await Task.sleep(for: patience)
            waitedAWhile = true
        }
    }

    private func draft(_ printer: DiscoveredPrinter, _ connector: ConnectorID) -> PrinterRecord {
        PrinterRecord(name: printer.suggestedName, connection: .init(connector: connector, address: printer.address))
    }
}

/// Why no printer turned up (forge-ios#27): Klipper printers are found only when Moonraker
/// announces them, which its `[zeroconf]` section turns on. Thingforge can't see or change
/// the printer's configuration, so this explains and points to Moonraker's documentation;
/// entering the address, the section below, always works.
struct NoPrinterFoundSection: View {
    static let moonrakerZeroconfDocs = URL(string: "https://moonraker.readthedocs.io/en/latest/configuration/#zeroconf")!
    @Environment(\.appGuides) private var guides

    var body: some View {
        Section {
            Label {
                VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                    Text("No printers found")
                    Text("Klipper printers show up here only when Moonraker announces them, which needs a [zeroconf] section in moonraker.conf. Many Klipper installs leave it out. Whoever looks after the printer can add it; Moonraker's documentation explains how.")
                        .font(.callout).foregroundStyle(.secondary)
                }
            } icon: {
                Image(systemName: "wifi.exclamationmark").foregroundStyle(.secondary)
            }
            Link(destination: Self.moonrakerZeroconfDocs) {
                Label("Moonraker's zeroconf documentation", systemImage: "arrow.up.forward.square")
            }
            if let page = guides?.helpPage("zeroconf") {
                NavigationLink { HelpView(page) } label: {
                    Label("Why a printer doesn't show up", systemImage: "book")
                }
            }
        } footer: {
            Text("You don't need it: enter the printer's address below, such as printer.local or its IP address.")
        }
    }
}

private struct FoundRow: View {
    let printer: DiscoveredPrinter
    let note: String?

    var body: some View {
        VStack(alignment: .leading) {
            Text(printer.suggestedName)
            Text("\(serviceTitle) · \(printer.host)")
                .font(.caption).foregroundStyle(.secondary)
            if let note {
                Text(note).font(.caption).foregroundStyle(.secondary)
            }
        }
        .foregroundStyle(note == nil ? .primary : .secondary)
    }

    private var serviceTitle: String {
        switch printer.service {
        case .moonraker: String(localized: "Klipper (Moonraker)")
        case .octoPrint: String(localized: "OctoPrint")
        case .prusaLink: String(localized: "PrusaLink")
        }
    }
}

/// One saved printer: its name, connection, machine and the hardware on it now.
struct PrinterRecordForm: View {
    let library: PrinterLibrary
    let isNew: Bool
    var onSaved: () -> Void = {}
    @Environment(\.dismiss) private var dismiss
    @State private var record: PrinterRecord
    @State private var apiKey: String
    @State private var requesting: Task<Void, Never>?
    @State private var message: String?
    @State private var confirmingForget = false
    private let original: PrinterRecord

    static let nozzleSizes: [Double] = [0.2, 0.25, 0.3, 0.4, 0.5, 0.6, 0.8, 1.0]

    init(library: PrinterLibrary, record: PrinterRecord, isNew: Bool, onSaved: @escaping () -> Void = {}) {
        self.library = library
        self.isNew = isNew
        self.onSaved = onSaved
        self.original = record
        _record = State(initialValue: record)
        _apiKey = State(initialValue: isNew ? "" : library.apiKey(for: record.id))
    }

    private var connector: ConnectorID { record.connection.connector }
    private var address: String { record.connection.address.trimmingCharacters(in: .whitespaces) }
    private var canSave: Bool {
        !address.isEmpty && (try? PrinterEndpoint(address)) != nil && (!PrinterConnectors.needsAPIKey(connector) || !apiKey.isEmpty)
    }

    var body: some View {
        Form {
            Section {
                LabeledContent("Connection", value: PrinterConnectors.title(connector))
                labeled("Name", TextField("Name", text: $record.name, prompt: Text(address.isEmpty ? String(localized: "Printer") : PrinterConnectors.displayAddress(address))))
            }

            Section {
                TextField(PrinterConnectors.placeholder(connector), text: $record.connection.address)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                    .textContentType(.URL)
            } header: {
                Text("Address")
            } footer: {
                Text("\(PrinterConnectors.footer(connector)) The printer's (or its host's) name or IP address on your network.")
            }

            if PrinterConnectors.needsAPIKey(connector) {
                Section {
                    SecureField("API key", text: $apiKey)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    if requesting == nil {
                        Button("Request a key from OctoPrint") { requestKey() }
                            .disabled(address.isEmpty)
                    } else {
                        HStack {
                            ProgressView()
                            Text("Approve Thingforge in OctoPrint's web interface…")
                        }
                        Button("Stop waiting", role: .cancel) { requesting?.cancel(); requesting = nil }
                    }
                } header: {
                    Text("Access")
                } footer: {
                    Text("Thingforge asks OctoPrint for its own key; you approve it in OctoPrint. The key stays in this device's Keychain.")
                }
            }

            Section {
                labeled("Model", TextField("Model", text: text(\.machine.model), prompt: Text("Ender-3, MK4…")))
                numberField("Width (X)", \.machine.buildVolume, \.x)
                numberField("Depth (Y)", \.machine.buildVolume, \.y)
                numberField("Height (Z)", \.machine.buildVolume, \.z)
            } header: {
                Text("Machine")
            } footer: {
                Text("Build volume in millimeters. Filled in from what the printer reports when it connects; check it.")
            }

            Section {
                Picker("Nozzle", selection: $record.hardware.nozzleDiameter) {
                    Text("Not set").tag(Double?.none)
                    ForEach(Self.nozzleSizes, id: \.self) { size in
                        Text("\(size.formatted()) mm").tag(Optional(size))
                    }
                }
                labeled("Nozzle material", TextField("Nozzle material", text: text(\.hardware.nozzleMaterial), prompt: Text("Brass…")))
                labeled("Loaded material", TextField("Loaded material", text: text(\.hardware.loadedMaterial), prompt: Text("PLA, PETG…")))
                labeled("Build plate", TextField("Build plate", text: text(\.hardware.buildPlate), prompt: Text("Textured PEI…")))
            } header: {
                Text("On the printer now")
            } footer: {
                Text("Before a remote start, the preflight checks the file against these.")
            }

            if !isNew || message != nil {
                Section {
                    if !isNew {
                        Button("Forget this printer", role: .destructive) { confirmingForget = true }
                    }
                } footer: {
                    if let message { Text(message) }
                }
            }
        }
        .navigationTitle(isNew ? String(localized: "New printer") : record.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(isNew ? "Add" : "Save") { save() }
                    .disabled(!canSave)
            }
        }
        .onDisappear { requesting?.cancel() }
        .confirmationDialog("Forget \(record.name)?", isPresented: $confirmingForget, titleVisibility: .visible) {
            Button("Forget printer", role: .destructive) {
                library.remove(record.id)
                dismiss()
            }
        } message: {
            Text("Thingforge removes its settings and API key. Nothing changes on the printer.")
        }
    }

    // MARK: Fields

    /// A text field with its label beside it, so a filled field still says what it is; the
    /// label keeps its width and the field takes the rest, stacked at accessibility sizes.
    private func labeled(_ title: LocalizedStringKey, _ field: TextField<Text>) -> some View {
        FormFieldRow(title: Text(title)) { field }
    }

    private func text(_ path: WritableKeyPath<PrinterRecord, String?>) -> Binding<String> {
        Binding(get: { record[keyPath: path] ?? "" }, set: { record[keyPath: path] = $0.isEmpty ? nil : $0 })
    }

    private func numberField(_ title: LocalizedStringKey, _ volume: WritableKeyPath<PrinterRecord, BuildVolume?>, _ axis: WritableKeyPath<BuildVolume, Double>) -> some View {
        FormFieldRow(title: Text(title)) {
            HStack(spacing: Tokens.Spacing.xs) {
                TextField(title, text: Binding(
                    get: { record[keyPath: volume].map { $0[keyPath: axis].formatted() } ?? "" },
                    set: { text in
                        var current = record[keyPath: volume] ?? BuildVolume(x: 0, y: 0, z: 0)
                        current[keyPath: axis] = Double(text.replacingOccurrences(of: ",", with: ".")) ?? 0
                        record[keyPath: volume] = current.x == 0 && current.y == 0 && current.z == 0 ? nil : current
                    }
                ), prompt: Text("Not set"))
                .keyboardType(.decimalPad)
                if record[keyPath: volume] != nil {
                    Text("mm").foregroundStyle(.secondary).accessibilityHidden(true)
                }
            }
        }
    }

    // MARK: Actions

    private func save() {
        var saved = record
        saved.connection.address = address
        saved.name = saved.name.trimmingCharacters(in: .whitespaces)
        if saved.name.isEmpty { saved.name = (try? PrinterEndpoint(address))?.baseURL.host() ?? address }
        if saved.hardware != original.hardware { saved.hardware.updated = Date() }
        library.save(saved, apiKey: PrinterConnectors.needsAPIKey(connector) ? apiKey : nil)
        // A new printer's `onSaved` closes the whole Add a printer flow (a sheet, or the
        // welcome's pushed screens); dismissing here as well could close what's under it.
        onSaved()
        if !isNew { dismiss() }
    }

    /// OctoPrint's AppKeys flow: the person approves the request in OctoPrint.
    private func requestKey() {
        let address = address
        message = nil
        requesting = Task {
            defer { requesting = nil }
            do {
                let appKeys = OctoPrintAppKeys(endpoint: try PrinterEndpoint(address))
                guard try await appKeys.isAvailable() else {
                    message = String(localized: "No OctoPrint that hands out keys answered at this address. Check the address, or copy a key from OctoPrint's settings (Application Keys).")
                    return
                }
                apiKey = try await appKeys.authorize(app: "Thingforge")
                message = String(localized: "Key received. Save to use it.")
            } catch is CancellationError {
            } catch PrinterError.cancelled {
            } catch {
                message = error.localizedDescription
            }
        }
    }
}

/// A form row with its label leading and its field trailing; at accessibility text sizes the
/// field goes under the label so neither is cut off.
private struct FormFieldRow<Field: View>: View {
    let title: Text
    @ViewBuilder var field: Field
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Tokens.Spacing.xs))
            : AnyLayout(HStackLayout(spacing: Tokens.Spacing.m))
        layout {
            title.fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: false)
            field.multilineTextAlignment(typeSize.isAccessibilitySize ? .leading : .trailing)
        }
        .accessibilityElement(children: .contain)
    }
}
