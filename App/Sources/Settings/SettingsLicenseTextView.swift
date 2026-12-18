// SPDX-License-Identifier: AGPL-3.0-only
import ForgeLocalModel
import ForgeUI
import SwiftUI

/// One license, readable on a phone: its name as a heading that wraps, a link to its source,
/// and the text as paragraphs that flow to the screen's width, selectable.
struct SettingsLicenseTextView: View {
    let notice: ThirdPartyNotice

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
                Text(notice.name).font(.title2.bold()).accessibilityAddTraits(.isHeader)
                Link(destination: notice.source) {
                    Label(notice.licence, systemImage: "arrow.up.right.square")
                }
                .font(.subheadline)
                ForEach(Array(Self.paragraphs(notice.text).enumerated()), id: \.offset) { _, paragraph in
                    Text(paragraph).font(.callout)
                }
            }
            .textSelection(.enabled)
            .padding(Tokens.Spacing.l)
            .frame(maxWidth: 680, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle(notice.licence)
        .navigationBarTitleDisplayMode(.inline)
    }

    /// The license's paragraphs: license files wrap lines at about 80 columns and separate
    /// paragraphs with blank lines (some with Windows line endings), so lines are joined
    /// within a paragraph and their indentation dropped.
    static func paragraphs(_ text: String) -> [String] {
        var paragraphs: [String] = []
        var lines: [String] = []
        func flush() {
            if !lines.isEmpty { paragraphs.append(lines.joined(separator: " ")) }
            lines = []
        }
        let text = text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        for raw in text.split(separator: "\n", omittingEmptySubsequences: false) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty { flush() } else { lines.append(line) }
        }
        flush()
        return paragraphs
    }
}
