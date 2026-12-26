// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// One license, readable on a phone: its name as a heading that wraps, its version and license, a
/// link to its source, and the text as paragraphs that flow to the screen's width, selectable.
struct SettingsLicenseTextView: View {
    let notice: LicenseNotice

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Tokens.Spacing.m) {
                Text(verbatim: notice.name).font(.title2.bold()).accessibilityAddTraits(.isHeader)
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                    Text(verbatim: notice.license)
                    Text(verbatim: notice.version)
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
                Link(destination: notice.source) {
                    Label("Source", systemImage: "arrow.up.right.square")
                }
                .font(.subheadline)
                ForEach(Array(Self.blocks(notice.text).enumerated()), id: \.offset) { _, block in
                    switch block {
                    case .paragraph(let words): Text(verbatim: words).font(.callout)
                    case .divider: Divider()
                    }
                }
            }
            .textSelection(.enabled)
            .padding(Tokens.Spacing.l)
            .frame(maxWidth: 680, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle("License")
        .navigationBarTitleDisplayMode(.inline)
    }

    /// A piece of a license's text.
    enum Block: Equatable {
        case paragraph(String)
        /// Where one license or section ends and the next begins.
        case divider
    }

    /// The license's paragraphs: license files wrap lines at about 80 columns and separate
    /// paragraphs with blank lines (some with Windows line endings), so lines are joined
    /// within a paragraph and their indentation dropped. A list item or a copyright line starts
    /// a paragraph of its own, and a line that only draws a rule ("-----") ends one and isn't shown.
    nonisolated static func blocks(_ text: String) -> [Block] {
        var blocks: [Block] = []
        var lines: [String] = []
        // Built once: long texts run to thousands of lines.
        let ownLine = /[-*•] |Copyright ?(\(|©|\d)/
        let rule = /-{3,}|={3,}/
        func flush() {
            if !lines.isEmpty { blocks.append(.paragraph(lines.joined(separator: " "))) }
            lines = []
        }
        let text = text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        for raw in text.split(separator: "\n", omittingEmptySubsequences: false) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            let isRule = line.wholeMatch(of: rule) != nil
            if line.isEmpty || isRule || line.starts(with: ownLine) { flush() }
            if !line.isEmpty && !isRule { lines.append(line) }
        }
        flush()
        return blocks
    }
}
