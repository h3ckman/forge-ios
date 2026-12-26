// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// Settings › About › Source Code: opens the code this build was made from, under its license.
struct SettingsSourceCodeRow: View {
    let source: BuildSource

    var body: some View {
        Link(destination: source.url) {
            LabeledContent {
                Image(systemName: "arrow.up.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            } label: {
                Text("Source Code")
                Text(verbatim: "AGPL-3.0 · \(source.version)")
            }
        }
        .accessibilityIdentifier("settings.source-code")
    }
}
