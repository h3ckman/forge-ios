// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// A finding in Printer Health's list: its severity as a symbol in the severity's color and in
/// words, as Health's Checklist gives each item a status line; then what it means, the next step,
/// and, when the log shows it, a link to those lines.
struct PrinterFindingRowView: View {
    let row: PrinterFindingRow

    var body: some View {
        if let evidence = row.evidence {
            NavigationLink(value: PrinterRoute.log(highlight: evidence)) { content }
                .accessibilityHint(Text("Shows it in the log."))
        } else {
            content
        }
    }

    /// The symbol sits by the title, not in the middle of a long row, as Health's Checklist puts it.
    private var content: some View {
        HStack(alignment: .firstTextBaseline, spacing: Tokens.Spacing.m) {
            Image(systemName: DoctorStyle.symbol(row.severity))
                .foregroundStyle(DoctorStyle.color(row.severity))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                    Text(row.title).font(.headline)
                    Text(row.severityWords).font(.subheadline).foregroundStyle(.secondary)
                }
                Text(row.detail).font(.callout)
                if let step = row.nextStep {
                    Label { Text(step) } icon: { Image(systemName: "wrench.and.screwdriver") }
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                if let link = row.evidenceTitle {
                    Text(link).font(.callout).foregroundStyle(.tint)
                }
            }
        }
        .padding(.vertical, Tokens.Spacing.xxs)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("printer-health.finding")
    }
}
