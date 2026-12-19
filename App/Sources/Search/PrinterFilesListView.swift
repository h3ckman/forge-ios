// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import PrinterKit
import SwiftUI

/// The printer's files, from Search's Printer rows: a list read from the printer; from the
/// results' See All, only those whose names match.
struct PrinterFilesListView: View {
    let printer: SearchBrowseState.Printer
    var matching: String?

    var body: some View {
        PrinterRemoteListView(printerName: printer.name, load: printer.files,
                              empty: ContentMessage(Text("No Files"), systemImage: "doc"),
                              placeholder: Self.placeholder) { files in
            List {
                Section {
                    ForEach(filtered(files)) { PrinterFileRowView(file: $0) }
                } footer: {
                    Text("On \(printer.name)")
                }
            }
        }
        .navigationTitle("Files")
    }

    private func filtered(_ files: [RemoteFile]) -> [RemoteFile] {
        guard let matching, !matching.isEmpty else { return files }
        return files.filter { $0.path.localizedCaseInsensitiveContains(matching) }
    }

    /// Rows laid out while the list loads, redacted.
    static let placeholder = (1...8).map {
        RemoteFile(path: "placeholder_part_\($0).gcode", modified: Date(timeIntervalSince1970: 1_796_900_000), size: 1_250_000)
    }
}
