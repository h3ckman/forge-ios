// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// The Printer tab with no printer (D-36): G-code can still go to Files, an SD card or the share
/// sheet. One empty state until a file is chosen (UI-22), then the Send G-code card. While demo
/// mode is off, the empty state also offers it, to try the tab with a simulated printer.
struct PrinterExportOnlyView: View {
    let store: PrinterStore
    let sending: GCodeSending
    let chooseFile: () -> Void
    let chooseFolder: () -> Void
    /// Optional, so a preview or test without it draws the tab without the offer.
    @Environment(DemoMode.self) private var demo: DemoMode?

    var body: some View {
        if sending.staged == nil {
            ContentUnavailableView {
                Label("No Printer", systemImage: "printer")
            } description: {
                Text("Save G-code to print it from Files or an SD card, or add a printer to watch and start prints here.")
            } actions: {
                Button("Choose G-code…", action: chooseFile)
                    .actionButton(.primary)
                    .accessibilityIdentifier("printer.export.choose")
                NavigationLink("Set Up a Printer", value: PrinterRoute.printers)
                NavigationLink("Learn More", value: PrinterRoute.help(.printers))
                if let demo, !demo.isOn {
                    Button("Try Demo Mode") { demo.isOn = true }
                        .accessibilityIdentifier("printer.export.demo")
                }
            }
            .disabled(sending.working)
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
                    SendGCodeCardView(store: store, sending: sending, chooseFile: chooseFile, chooseFolder: chooseFolder,
                                      preflight: {})
                    NavigationLink("Set Up a Printer", value: PrinterRoute.printers)
                }
                .frame(maxWidth: 600)
                .frame(maxWidth: .infinity)
            }
            .contentMargins(.horizontal, Tokens.Spacing.l, for: .scrollContent)
            .contentMargins(.vertical, Tokens.Spacing.l, for: .scrollContent)
            .background(Backdrop.groupedBackground)
        }
    }
}
