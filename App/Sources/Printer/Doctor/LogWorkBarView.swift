// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// What the log browser is doing (filtering, searching, reading earlier lines from the
/// printer), with its progress and Stop, in a bar at the bottom of the log.
struct LogWorkBarView: View {
    let browser: LogBrowser

    var body: some View {
        HStack(spacing: Tokens.Spacing.m) {
            switch browser.work {
            case .reading(let share):
                ProgressView(value: share) {
                    browser.filter.query.isEmpty ? Text("Filtering the log…") : Text("Searching the log…")
                }
            default:
                ProgressView { Text("Reading earlier lines from the printer…") }
            }
            Button("Stop", systemImage: "stop.fill", role: .cancel) { browser.cancel() }
                .actionButton(.secondary)
                .accessibilityIdentifier("log.stop")
        }
        .font(.callout)
        .padding()
    }
}
