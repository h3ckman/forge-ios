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
                // A second line's own style fades the link's tint, and iOS's gray is under 4.5:1 in Light (UI-41).
                Text(verbatim: "AGPL-3.0 · \(source.version)").foregroundStyle(Color.primary)
            }
        }
        .accessibilityIdentifier("settings.source-code")
    }
}

#Preview("Source Code") { List { SettingsSourceCodeRow(source: BuildSource(tag: "ios-v1.0.0")) } }
#Preview("Source Code, development build · AX5") {
    List { SettingsSourceCodeRow(source: BuildSource(tag: nil)) }.dynamicTypeSize(.accessibility5)
}
