// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import PrinterDoctor
import SwiftUI

/// A recent job in Printer Health: the file, how it ended (a symbol in the job's color, and
/// words) and when. When the log shows how it ended, the row opens the log at those lines.
struct PrintJobRowView: View {
    let job: JobEnd
    let evidence: LogRange?

    var body: some View {
        if let evidence {
            NavigationLink(value: PrinterRoute.log(highlight: evidence)) { content }
                .accessibilityHint(Text("Shows it in the log."))
        } else {
            content
        }
    }

    private var content: some View {
        HStack(alignment: .firstTextBaseline, spacing: Tokens.Spacing.m) {
            Image(systemName: job.endSymbol)
                .foregroundStyle(job.endColor)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(job.file).lineLimit(2)
                Text(DoctorText.cause(job)).font(.subheadline).foregroundStyle(.secondary)
                if let ended = job.ended {
                    Text(ended.formatted(date: .abbreviated, time: .shortened))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("printer-health.job")
    }
}
