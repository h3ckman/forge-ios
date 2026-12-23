// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// A license kept on the web, in Settings' license pages: its name and license, opening the page
/// with the row end that leaves the app (UI-10).
struct SettingsLicenseLinkRow: View {
    let name: Text
    let licence: String
    let url: URL

    var body: some View {
        Link(destination: url) {
            LabeledContent {
                Image(systemName: "arrow.up.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            } label: {
                name
                Text(verbatim: licence)
            }
        }
    }
}
