// SPDX-License-Identifier: AGPL-3.0-only
import Diagnostics
import SwiftUI

/// After a crash, when the person turned on Offer to Send After a Crash: the report, with
/// Send, Email and Delete, at half height first. The X is Not Now (UI-16: an inline title,
/// so it leads). Nothing goes unless they send it.
struct ProblemReportOfferView: View {
    let report: ProblemReport
    var model: ProblemReports = .shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ProblemReportView(model: model, reports: [report])
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(role: .close) { dismiss() }
                            .accessibilityLabel(Text("Not Now"))
                            .accessibilityIdentifier("problem-report.not-now")
                    }
                }
        }
        .presentationDetents([.medium, .large])
    }
}

#if DEBUG
#Preview("Offer") {
    Color.clear.sheet(isPresented: .constant(true)) {
        ProblemReportOfferView(report: ProblemReportSamples.reports()[0])
    }
}
#endif
