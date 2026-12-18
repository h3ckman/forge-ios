// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import PrinterKit
import SwiftUI

/// The printer's files, from Search's Printer rows: a list read from the printer.
struct PrinterFilesListView: View {
    let printer: SearchBrowseState.Printer

    var body: some View {
        PrinterRemoteListView(printerName: printer.name, load: printer.files,
                              empty: ContentMessage(Text("No Files"), systemImage: "doc"),
                              placeholder: Self.placeholder) { files in
            List {
                Section {
                    ForEach(files) { PrinterFileRowView(file: $0) }
                } footer: {
                    Text("On \(printer.name)")
                }
            }
        }
        .navigationTitle("Files")
    }

    /// Rows laid out while the list loads, redacted.
    static let placeholder = (1...8).map {
        RemoteFile(path: "placeholder_part_\($0).gcode", modified: Date(timeIntervalSince1970: 1_796_900_000), size: 1_250_000)
    }
}
