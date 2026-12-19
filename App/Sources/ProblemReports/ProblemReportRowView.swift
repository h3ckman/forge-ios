// SPDX-License-Identifier: AGPL-3.0-only
import Diagnostics
import ForgeUI
import SwiftUI

/// One problem in the list: its kind's tile, what happened (bold while unread), and when,
/// the version, how many times and whether it was sent.
struct ProblemReportRowView: View {
    let group: ProblemReportsView.Group

    var body: some View {
        let report = group.latest
        IconTileRow(title, subtitle: details, systemImage: ProblemReportText.symbol(report.diagnostic.kind),
                    color: ProblemReportRowView.color(report.diagnostic.kind))
    }

    private var title: Text {
        Text(ProblemReportText.title(group.latest.summary))
            .fontWeight(group.reports.contains { !$0.seen } ? .semibold : .regular)
    }

    /// "12 Dec at 14:03 · 0.1.0 · 3 times · Sent"; the date in the view's own time zone.
    private var details: Text {
        let report = group.latest
        var rest: [String] = []
        if let version = report.context?.appVersion ?? report.diagnostic.metadata.appVersion, !version.isEmpty { rest.append(version) }
        if group.reports.count > 1 { rest.append(String(localized: "\(group.reports.count) times")) }
        if report.sentAt != nil { rest.append(String(localized: "Sent")) }
        let date = Text(report.occurredAt ?? report.receivedAt, format: .dateTime.day().month().hour().minute())
        guard !rest.isEmpty else { return date }
        return Text("\(date) · \(rest.joined(separator: " · "))")
    }

    /// A crash in the critical color; a hang or strain in the warning color.
    static func color(_ kind: DiagnosticKind) -> Color {
        Color(kind == .crash ? Tokens.Color.Status.critical : Tokens.Color.Status.warning)
    }
}
