// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import PrinterKit
import SwiftUI
import UIKit

/// Adding a printer, as a task sheet with its own stack (UI-15, 16): printers announcing
/// themselves on this network as they answer, why one may not show up, and entering an address
/// by hand; each pushes the connection step. After the Gallery's Add Printer scene and Home's Add
/// Accessory, which searches as soon as it opens. Opening it starts the browse, which is what
/// makes iOS ask for Local Network access.
struct AddPrinterSheetView: View {
    let library: PrinterLibrary
    var discovery: any PrinterDiscovery = BonjourPrinterDiscovery()
    /// How long to look before explaining why nothing turned up.
    var patience: Duration = .seconds(6)
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.forgeMotion) private var motion
    @State private var draft = PrinterDraft.blank
    /// The step the draft was filled for, so going back and in again keeps what was typed.
    @State private var filledFor: AddPrinterRoute?
    @State private var newID = UUID()
    @State private var found: [DiscoveredPrinter] = []
    @State private var access: LocalNetworkAccess = .unknown
    @State private var waitedAWhile = false

    var body: some View {
        TaskSheet(title: Text("Add Printer"), isValid: draft.isValid, hasChanges: draft.differs(from: .blank),
                  discardWords: .init(question: Text("Discard this printer?"), discard: Text("Discard"),
                                      keepEditing: Text("Keep Editing")),
                  onConfirm: save) {
            Form {
                networkSection
                if waitedAWhile, found.isEmpty, access != .blocked {
                    PrinterNotFoundSectionView()
                }
                Section("Other Ways") {
                    NavigationLink(value: AddPrinterRoute.address) {
                        IconTileRow(Text("Enter an Address"), subtitle: Text("Klipper (Moonraker) or OctoPrint"),
                                    systemImage: "network", color: .blue)
                    }
                    .accessibilityIdentifier("printer-setup.enter-address")
                }
            }
            .paced(value: found.count)
            .navigationDestination(for: AddPrinterRoute.self) { route in
                switch route {
                case .found, .address:
                    PrinterConnectionStepView(draft: $draft, id: newID, confirm: save)
                        .onAppear { fill(for: route) }
                case .help(let topic):
                    if let page = HelpPage(topic) {
                        HelpView(page)
                    } else {
                        ContentUnavailableView("No Help Page", systemImage: "questionmark.circle")
                    }
                }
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

    private var networkSection: some View {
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
                .accessibilityIdentifier("printer-setup.open-settings")
            }
            ForEach(found) { printer in
                foundRow(printer)
                    .transition(motion.transition(.opacity.combined(with: .move(edge: .top))))
            }
            if access != .blocked, found.isEmpty || !waitedAWhile {
                Label {
                    Text(waitedAWhile ? "Still looking…" : "Looking for printers…").foregroundStyle(.secondary)
                } icon: {
                    ProgressView()
                }
                .accessibilityIdentifier("printer-setup.searching")
            }
        } header: {
            Text("On This Network")
        } footer: {
            if waitedAWhile, !found.isEmpty {
                Text("Found ^[\(found.count) printer](inflect: true). Thingforge asked your Wi-Fi only; nothing left your network.")
            } else {
                Text("Thingforge asks your Wi-Fi for Moonraker and OctoPrint. Nothing leaves your network.")
            }
        }
    }

    @ViewBuilder private func foundRow(_ printer: DiscoveredPrinter) -> some View {
        let subtitle = Text(verbatim: "\(printer.serviceTitle) · \(printer.host)")
        let color = PersonalTouch.suggested(for: printer.suggestedName).color.color
        if printer.connector == nil {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                IconTileRow(Text(printer.suggestedName), subtitle: subtitle, systemImage: "printer", color: .gray)
                Text("Thingforge can't talk to this kind of printer yet. Export works with any printer.")
                    .font(.footnote)
            }
            .foregroundStyle(.secondary)
            .accessibilityElement(children: .combine)
        } else if printer.isSaved(in: library.records) {
            IconTileRow(Text(printer.suggestedName), subtitle: subtitle, value: Text("Added"),
                        systemImage: "printer.fill", color: color)
        } else {
            NavigationLink(value: AddPrinterRoute.found(printer)) {
                IconTileRow(Text(printer.suggestedName), subtitle: subtitle, systemImage: "printer.fill", color: color)
            }
            .accessibilityIdentifier("printer-setup.found")
        }
    }

    /// Fills the form for the step that was chosen, unless it's already filled for it.
    private func fill(for route: AddPrinterRoute) {
        guard filledFor != route else { return }
        filledFor = route
        switch route {
        case .found(let printer): draft = PrinterDraft(found: printer) ?? .blank
        default: draft = .blank
        }
    }

    private func save() {
        library.save(draft.record(id: newID), apiKey: draft.savedAPIKey)
        dismiss()
    }
}
