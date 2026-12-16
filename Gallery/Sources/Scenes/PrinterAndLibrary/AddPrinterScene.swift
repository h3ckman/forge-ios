// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import UIKit

/// The printers page with Add Printer: the nested-presentations pattern end to end. + grows the
/// task sheet out of the bar; printers appear in it as the network answers; choosing one pushes
/// its connection step, with the connector and color as menus in the rows; the check fills once
/// the form is valid, and closing with changes asks first.
struct AddPrinterPage: View {
    let context: EntryContext
    @Environment(\.presentsOnAppear) private var presentsOnAppear
    @State private var adds = false
    @State private var added: [PrinterDraft] = []
    @Namespace private var zoom

    var body: some View {
        NavigationStack {
            List {
                ForEach(added) { draft in
                    StatusRow(Text(draft.name), detail: Text(context.text(draft.detail)), state: .idle,
                              stateLabel: Text(context.text("Connected"))) {
                        IdentityBadge(draft.touch, size: .small)
                    }
                    .transition(.opacity)
                }
                ForEach(context.printers) { printer in
                    StatusRow(Text(context.text(printer.name)), detail: Text(context.text("\(printer.model) · \(printer.connector)")),
                              state: printer.badgeState) {
                        IdentityBadge(Samples.touch(for: printer), size: .small)
                    }
                }
            }
            .overlay {
                if added.isEmpty && context.printers.isEmpty {
                    ContentUnavailableView {
                        Label(context.text("No Printers"), systemImage: "printer")
                    } description: {
                        Text(context.text("Add a printer on your network, or one you send files to yourself."))
                    } actions: {
                        Button(context.text("Add Printer"), systemImage: "plus") { adds = true }.actionButton(.primary)
                    }
                }
            }
            .navigationTitle(context.text("Printers"))
            .navigationSubtitle(Text(context.text("\(context.printers.count + added.count) printers")))
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button(context.text("Add Printer"), systemImage: "plus") { adds = true }
                        .accessibilityIdentifier(context.id("add"))
                }
                .zoomSource(id: "add", in: zoom)
            }
        }
        .sheet(isPresented: $adds) {
            AddPrinterSheet(context: context) { draft in
                withAnimation { added.insert(draft, at: 0) }
            }
            .zoomTransition(from: "add", in: zoom)
        }
        .onAppear { if presentsOnAppear { adds = true } }
    }
}

/// How Thingforge talks to a printer (D-39), in the words the sheet uses.
enum SceneConnector: String, CaseIterable, Identifiable, Hashable {
    case moonraker = "Moonraker", octoPrint = "OctoPrint", export = "Export Only"
    var id: String { rawValue }

    var detail: String {
        switch self {
        case .moonraker: "Klipper printers, and any Pi running Klipper."
        case .octoPrint: "Printers run by OctoPrint. Its API key stays in this device's Keychain."
        case .export: "No connection: Thingforge saves G-code for you to send yourself."
        }
    }
}

/// The printer being added.
struct PrinterDraft: Identifiable, Equatable {
    var id = UUID()
    var name = ""
    var connector = SceneConnector.moonraker
    var host = ""
    var apiKey = ""
    /// The chosen color; nil follows the name's suggested look.
    var color: IdentityColor?
    var foundID: String?

    static let blank = PrinterDraft(id: UUID(uuidString: "00000000-0000-0000-0000-000000000000")!)

    init(id: UUID = UUID()) { self.id = id }

    init(_ found: Samples.FoundPrinter) {
        name = found.name
        connector = SceneConnector(rawValue: found.connector) ?? .moonraker
        host = found.host
        foundID = found.id
    }

    var touch: PersonalTouch {
        let suggested = PersonalTouch.suggested(for: name.isEmpty ? "Printer" : name)
        return color.map(suggested.recolored) ?? suggested
    }

    /// A host name or address, with a dot or a colon in it and no spaces.
    var hostLooksRight: Bool {
        let trimmed = host.trimmingCharacters(in: .whitespaces)
        return trimmed.count >= 3 && !trimmed.contains(" ") && (trimmed.contains(".") || trimmed.contains(":"))
    }

    var isValid: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty
            && (connector == .export || hostLooksRight)
            && (connector != .octoPrint || !apiKey.isEmpty)
    }

    var detail: String { connector == .export ? connector.rawValue : "\(host) · \(connector.rawValue)" }

    /// Whether anything differs from a blank form; the id never counts.
    func differs(from other: PrinterDraft) -> Bool {
        name != other.name || connector != other.connector || host != other.host || apiKey != other.apiKey
            || color != other.color || foundID != other.foundID
    }
}

/// The task sheet: printers found on the network, and the other ways to add one.
private struct AddPrinterSheet: View {
    let context: EntryContext
    let add: (PrinterDraft) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.isGallerySnapshot) private var isSnapshot
    @Environment(\.forgeMotion) private var motion
    @State private var draft = PrinterDraft.blank
    @State private var answered: [Samples.FoundPrinter] = []
    @State private var searched = false

    /// The printers found so far; in snapshots, all of them, as the sheet looks once the network answered.
    private var found: [Samples.FoundPrinter] { isSnapshot ? Samples.foundPrinters : answered }
    private var searching: Bool { !isSnapshot && !searched }

    var body: some View {
        TaskSheet(title: Text(context.text("Add Printer")), isValid: draft.isValid, hasChanges: draft.differs(from: .blank),
                  discardWords: .init(question: Text(context.text("Discard this printer?")),
                                      discard: Text(context.text("Discard")),
                                      keepEditing: Text(context.text("Keep Editing"))),
                  onConfirm: confirm) {
            Form {
                Section {
                    ForEach(found) { printer in
                        NavigationLink(value: ConnectionRoute.found(printer.id)) {
                            IconTileRow(Text(context.text(printer.name)), subtitle: Text(verbatim: "\(printer.host) · \(printer.connector)"),
                                        systemImage: "printer.fill", color: Color(Tokens.Color.Data.series1))
                        }
                        .transition(motion.transition(.opacity.combined(with: .move(edge: .top))))
                        .accessibilityIdentifier(context.id("found.\(printer.id)"))
                    }
                    if searching {
                        Label {
                            Text(context.text("Looking for printers…")).foregroundStyle(.secondary)
                        } icon: {
                            ProgressView()
                        }
                        .accessibilityIdentifier(context.id("searching"))
                    }
                } header: {
                    Text(context.text("On This Network"))
                } footer: {
                    Text(context.text(searching
                        ? "Thingforge asks your Wi-Fi for Moonraker and OctoPrint. Nothing leaves your network."
                        : "Found \(found.count) printers. Thingforge asked your Wi-Fi only; nothing left your network."))
                }
                Section(context.text("Other Ways")) {
                    NavigationLink(value: ConnectionRoute.manual) {
                        IconTileRow(Text(context.text("Enter an Address")), subtitle: Text(context.text("Moonraker or OctoPrint")),
                                    systemImage: "network", color: .blue)
                    }
                    .accessibilityIdentifier(context.id("manual"))
                    NavigationLink(value: ConnectionRoute.export) {
                        IconTileRow(Text(context.text("Export Only")), subtitle: Text(context.text("Save G-code and send it yourself")),
                                    systemImage: "square.and.arrow.up", color: .gray)
                    }
                }
            }
            .paced(value: found.count)
            .navigationDestination(for: ConnectionRoute.self) { route in
                ConnectionStep(context: context, draft: $draft, source: route, confirm: confirm)
            }
            .task { await discover() }
        }
    }

    private func discover() async {
        guard !isSnapshot, answered.isEmpty else { return }
        for printer in Samples.foundPrinters {
            try? await Task.sleep(for: .seconds(motion.duration(1.2)))
            if Task.isCancelled { return }
            answered.append(printer)
        }
        searched = true
    }

    private func confirm() {
        add(draft)
        dismiss()
    }
}

/// The way into the connection step: a printer found on the network, an address, or export only.
private enum ConnectionRoute: Hashable {
    case found(String)
    case manual
    case export
}

/// The pushed step: the printer's name and look, how to reach it, and a test. Its check fills
/// once the name and address are there.
private struct ConnectionStep: View {
    let context: EntryContext
    @Binding var draft: PrinterDraft
    let source: ConnectionRoute
    let confirm: () -> Void
    @State private var test = TestState.untested
    @FocusState private var focus: Field?
    @Environment(\.forgeMotion) private var motion

    private enum Field { case name, host, key }
    private enum TestState: Equatable { case untested, testing, reached }

    var body: some View {
        Form {
            Section {
                HStack(spacing: Tokens.Spacing.m) {
                    IdentityBadge(draft.touch)
                    TextField(text: $draft.name, prompt: Text(context.text("Printer Name"))) {
                        Text(context.text("Name"))
                    }
                    .focused($focus, equals: .name)
                    .submitLabel(.next)
                    .accessibilityIdentifier(context.id("name"))
                }
                Picker(selection: $draft.color) {
                    Label(context.text("From the Name"), systemImage: "textformat").tag(IdentityColor?.none)
                    ForEach(IdentityColor.allCases) { color in
                        Text(color.name).tag(IdentityColor?.some(color))
                    }
                } label: {
                    Text(context.text("Color"))
                } currentValueLabel: {
                    // A menu picker draws its value as text and a symbol in its tint, so the dot is
                    // a symbol image that keeps its own color.
                    Label {
                        draft.color == nil ? Text(context.text("From the Name")) : Text(draft.touch.color.name)
                    } icon: {
                        Image(uiImage: Self.dot(draft.touch.color.color))
                    }
                }
                .pickerStyle(.menu)
                .accessibilityIdentifier(context.id("color-menu"))
            } footer: {
                Text(context.text("Its color tells it apart in the tab bar, widgets and the Live Activity."))
            }

            Section {
                Picker(context.text("Connector"), selection: $draft.connector) {
                    ForEach(SceneConnector.allCases) { connector in
                        Text(context.text(connector.rawValue)).tag(connector)
                    }
                }
                .pickerStyle(.menu)
                .accessibilityIdentifier(context.id("connector"))
                if draft.connector != .export {
                    TextField(text: $draft.host, prompt: Text(verbatim: "printer.local")) {
                        Text(context.text("Address"))
                    }
                    .keyboardType(.URL)
                    .textContentType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($focus, equals: .host)
                    .accessibilityIdentifier(context.id("host"))
                }
                if draft.connector == .octoPrint {
                    SecureField(text: $draft.apiKey, prompt: Text(context.text("Required"))) {
                        Text(context.text("API Key"))
                    }
                    .focused($focus, equals: .key)
                    .accessibilityIdentifier(context.id("api-key"))
                }
            } header: {
                Text(context.text("Connection"))
            } footer: {
                Text(context.text(draft.connector.detail))
            }

            if draft.connector != .export {
                Section {
                    Button {
                        Task { await runTest() }
                    } label: {
                        LabeledContent {
                            switch test {
                            case .untested: EmptyView()
                            case .testing: ProgressView()
                            case .reached:
                                Label(context.text("Reached"), systemImage: "checkmark.circle.fill")
                                    .foregroundStyle(Color(Tokens.Color.Status.success))
                            }
                        } label: {
                            Text(context.text("Test Connection"))
                        }
                    }
                    .disabled(!draft.hostLooksRight || test == .testing)
                    .accessibilityIdentifier(context.id("test"))
                }
            }
        }
        .navigationTitle(context.text(source == .export ? "Export Only" : "Connection"))
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(role: .confirm, action: confirm)
                    .disabled(!draft.isValid)
                    .accessibilityIdentifier(context.id("confirm"))
            }
        }
        .onAppear(perform: fill)
        .onChange(of: draft.host) { test = .untested }
        .paced(value: draft.connector)
        .sensoryFeedback(.success, trigger: test) { _, now in now == .reached }
    }

    /// Fills the form for the way in that was chosen, unless it's already filled for it.
    private func fill() {
        switch source {
        case .manual:
            guard draft.foundID != nil || draft.connector == .export else { return }
            draft = PrinterDraft()
            focus = .name
        case .export:
            guard draft.connector != .export else { return }
            draft = PrinterDraft()
            draft.connector = .export
            focus = .name
        case .found(let id):
            guard draft.foundID != id, let found = Samples.foundPrinters.first(where: { $0.id == id }) else { return }
            draft = PrinterDraft(found)
        }
    }

    private func runTest() async {
        test = .testing
        try? await Task.sleep(for: .seconds(motion.duration(1)))
        test = .reached
    }
}

extension ConnectionStep {
    /// A small filled circle in `color`, drawn in its own color rather than the menu's tint.
    static func dot(_ color: Color) -> UIImage {
        let symbol = UIImage(systemName: "circle.fill", withConfiguration: UIImage.SymbolConfiguration(textStyle: .caption1))
        return symbol?.withTintColor(UIColor(color), renderingMode: .alwaysOriginal) ?? UIImage()
    }
}
