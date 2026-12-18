// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import PrinterKit
import SwiftUI

/// The printer's past jobs, from Search's Printer rows: a plain list by day with the day's title
/// pinned as it scrolls, as Safari's History does, and how each job ended as its value.
struct PrinterHistoryListView: View {
    let printer: SearchBrowseState.Printer

    var body: some View {
        PrinterRemoteListView(printerName: printer.name, load: printer.history,
                              empty: ContentMessage(Text("No Prints Yet"), systemImage: "clock"),
                              placeholder: Self.placeholder) { jobs in
            List {
                ForEach(PrinterHistoryDay.days(jobs)) { day in
                    Section(day.title()) {
                        ForEach(day.jobs) { PrinterHistoryRowView(job: $0) }
                    }
                }
            }
            .listStyle(.plain)
        }
        .navigationTitle("History")
    }

    /// Rows laid out while the list loads, redacted.
    static let placeholder = (1...8).map {
        JobRecord(id: "placeholder-\($0)", file: "placeholder_part.gcode", state: .complete,
                  ended: Date(timeIntervalSince1970: 1_796_900_000), printingTime: 5_400)
    }
}
