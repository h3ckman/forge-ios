// SPDX-License-Identifier: AGPL-3.0-only
import Diagnostics
import SwiftUI

/// `SettingsRoute.problemReport`'s page: the problem's reports as they were when it was pushed,
/// so deleting them from the page doesn't empty it before it closes.
struct ProblemReportRouteView: View {
    let model: ProblemReports
    @State private var reports: [ProblemReport]

    init(model: ProblemReports, groupID: String) {
        self.model = model
        let group = ProblemReportsView.groups(model.reports).first { $0.id == groupID }
        _reports = State(initialValue: group?.reports ?? [])
    }

    var body: some View {
        if reports.isEmpty {
            ContentUnavailableView("Report Deleted", systemImage: "trash")
        } else {
            ProblemReportView(model: model, reports: reports)
        }
    }
}
