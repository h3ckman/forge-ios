// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import Sampo3DGeometry
import SwiftUI

/// Settings › About › Licenses › Generator Fonts: each font Sampo3D compiles in for the text
/// generators, with its license, and where the license texts live.
struct SettingsGeneratorFontsView: View {
    /// The fonts Sampo3D compiles in, each with its license.
    static let fonts = Generators.fonts.filter(\.isBundled)
    /// The bundled fonts' licenses, each once, as Licenses' row and the link show them.
    static let licenses = Set(fonts.compactMap(\.license)).sorted().joined(separator: ", ")

    var body: some View {
        List {
            Section {
                ForEach(Self.fonts) { font in
                    VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                        Text(verbatim: font.name)
                        Text(verbatim: font.license ?? "").font(.subheadline).foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
                SettingsLicenseLinkRow(name: Text("Font Licenses"), licence: Self.licenses,
                                       url: URL(string: "https://github.com/h3ckman/sampo-3d/tree/main/third_party/fonts")!)
            } footer: {
                Text("The fonts generators set letters in come from Google Fonts. Each keeps its own license, and none is sold on its own.")
            }
        }
        .navigationTitle("Generator Fonts")
        .navigationBarTitleDisplayMode(.inline)
    }
}

