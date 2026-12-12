// SPDX-License-Identifier: AGPL-3.0-only
import ForgeLocalModel
import ForgeUI
import SwiftUI

/// Settings › About › Licenses: third-party code and models shipped with or downloaded by
/// Forge, each with its full licence text (forge D-23).
struct LicensesView: View {
    private let notices = ThirdPartyNotice.localModel

    var body: some View {
        List {
            Section {
                ForEach(notices) { notice in
                    NavigationLink { LicenceTextView(notice: notice) } label: {
                        VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                            Text(notice.name)
                            Text(notice.licence).font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                }
            } header: {
                Text("On-device AI")
            } footer: {
                Text("Thingforge's on-device model runs with llama.cpp. The model file is downloaded separately and keeps its own licence.")
            }
            Section {
                Link(destination: URL(string: "https://github.com/ChimeHQ/Meter/blob/main/LICENSE")!) {
                    VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                        Text(verbatim: "Meter (ChimeHQ)")
                        Text(verbatim: "BSD 3-Clause").font(.subheadline).foregroundStyle(.secondary)
                    }
                }
            } header: {
                Text("Test data")
            } footer: {
                Text("Sample MetricKit reports from Meter check how Thingforge reads problem reports. They're used in Thingforge's tests and aren't part of the app.")
            }
        }
        .navigationTitle("Licenses")
    }
}

/// One licence, readable on a phone: its name as a heading that wraps, and the text as
/// paragraphs that flow to the screen's width.
struct LicenceTextView: View {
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

    /// The licence's paragraphs: licence files wrap lines at about 80 columns and separate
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
