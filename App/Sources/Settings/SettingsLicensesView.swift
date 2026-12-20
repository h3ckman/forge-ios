// SPDX-License-Identifier: AGPL-3.0-only
import ForgeLocalModel
import ForgeUI
import Sampo3DGeometry
import SwiftUI

/// Settings › About › Licenses: third-party code and models shipped with or downloaded by
/// Thingforge, each with its full license text (forge D-23).
struct SettingsLicensesView: View {
    private let notices = ThirdPartyNotice.localModel
    /// The fonts Sampo3D compiles in for the text generators, each with its license.
    private let fonts = Generators.fonts.filter(\.isBundled)

    var body: some View {
        List {
            Section {
                ForEach(notices) { notice in
                    NavigationLink(value: SettingsRoute.license(notice)) {
                        VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                            Text(notice.name)
                            Text(notice.licence).font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                }
            } header: {
                Text("On-Device AI")
            } footer: {
                Text("Thingforge's on-device model runs with llama.cpp. The model file is downloaded separately and keeps its own license.")
            }
            Section {
                link(Text(verbatim: "Sampo3D"), licence: "MPL-2.0", to: URL(string: "https://github.com/h3ckman/sampo-3d/blob/main/LICENSE")!)
            } header: {
                Text("3D Library")
            } footer: {
                Text("Sampo3D draws the plate and makes the parts generators build.")
            }
            Section {
                ForEach(fonts) { font in
                    VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                        Text(verbatim: font.name)
                        Text(verbatim: font.license ?? "").font(.subheadline).foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
                link(Text("Font Licenses"), licence: "OFL-1.1, Apache-2.0",
                     to: URL(string: "https://github.com/h3ckman/sampo-3d/tree/main/third_party/fonts")!)
            } header: {
                Text("Generator Fonts")
            } footer: {
                Text("The fonts generators set letters in come from Google Fonts. Each keeps its own license, and none is sold on its own.")
            }
            Section {
                link(Text(verbatim: "Meter (ChimeHQ)"), licence: "BSD 3-Clause", to: URL(string: "https://github.com/ChimeHQ/Meter/blob/main/LICENSE")!)
            } header: {
                Text("Test Data")
            } footer: {
                Text("Sample MetricKit reports from Meter check how Thingforge reads problem reports. They're used in Thingforge's tests and aren't part of the app.")
            }
        }
        .navigationTitle("Licenses")
        .navigationBarTitleDisplayMode(.inline)
    }

    /// A license kept on the web: its name and license, opening the page.
    private func link(_ name: Text, licence: String, to url: URL) -> some View {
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
