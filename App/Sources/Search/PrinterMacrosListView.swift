// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import PrinterKit
import SwiftUI

/// The printer's macros, from Search's Printer rows: their names and what each says it does.
/// Running one moves the printer, so it stays on the Printer tab.
struct PrinterMacrosListView: View {
    let printer: SearchBrowseState.Printer

    var body: some View {
        PrinterRemoteListView(printerName: printer.name, load: printer.macros,
                              empty: ContentMessage(Text("No Macros"), systemImage: "number"),
                              placeholder: Self.placeholder) { macros in
            List {
                Section {
                    ForEach(macros) { PrinterMacroRowView(macro: $0) }
                } footer: {
                    Text("On \(printer.name)")
                }
            }
        }
        .navigationTitle("Macros")
    }

    /// Rows laid out while the list loads, redacted.
    static let placeholder = (1...8).map { Macro(name: "PLACEHOLDER_MACRO_\($0)", description: "A placeholder macro") }
}
