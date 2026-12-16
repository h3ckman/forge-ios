// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// Settings › About: the build, what the registry holds, the rules page it bundles, licenses,
/// and the Gallery's guide on GitHub.
struct AboutSettings: View {
    private enum Route: Hashable { case licenses }

    private static let guide = URL(string: "https://github.com/h3ckman/forge-ios/blob/main/docs/ui/gallery.md")!

    var body: some View {
        Form {
            Section {
                LabeledContent("Version", value: Self.version)
            } footer: {
                Text("Thingforge's Gallery: iOS's own controls and our kit, live, with the switches to judge them.")
            }

            Section {
                LabeledContent("Entries") { Text(Registry.all.count, format: .number) }
                LabeledContent("Variants") { Text(Registry.all.reduce(0) { $0 + $1.variants.count }, format: .number) }
                LabeledContent("States") { Text(Registry.all.reduce(0) { $0 + $1.states.count }, format: .number) }
                ForEach(Layer.allCases) { layer in
                    LabeledContent {
                        Text(Registry.all.filter { $0.layer == layer }.count, format: .number)
                    } label: {
                        Label { Text(layer.name) } icon: { Image(systemName: layer.systemImage) }
                    }
                }
            } header: {
                Text("Registry")
            } footer: {
                Text("Variants and states are counted across every entry; the snapshot tests draw each native and kit entry in all of them.")
            }

            Section {
                LabeledContent("Rules") { Text(RulesDocument.bundled.rules.count, format: .number) }
                LabeledContent("Updated", value: Self.rulesUpdated ?? String(localized: "Unknown"))
            } header: {
                Text("Rules")
            } footer: {
                Text("The rules page, docs/conventions/ui.md, as it was bundled into this build.")
            }

            Section {
                NavigationLink(value: Route.licenses) {
                    Text("Licenses")
                }
                .accessibilityIdentifier("settings.about.licenses")
                Link(destination: Self.guide) {
                    LabeledContent {
                        Image(systemName: "arrow.up.forward")
                    } label: {
                        Text("The Gallery's Guide on GitHub")
                    }
                }
                .accessibilityIdentifier("settings.about.guide")
            } footer: {
                Text("The guide, docs/ui/gallery.md, opens in your browser.")
            }
        }
        .navigationDestination(for: Route.self) { _ in LicensesView() }
        .navigationTitle("About")
        .navigationBarTitleDisplayMode(.inline)
    }

    /// "1.0 (42)", from the bundle.
    static var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(short) (\(build))"
    }

    /// The rules page's `**Updated:**` date, read from the bundled file.
    static let rulesUpdated: String? = {
        guard let url = Bundle.main.url(forResource: "ui", withExtension: "md"),
              let text = try? String(contentsOf: url, encoding: .utf8),
              let match = text.firstMatch(of: /\*\*Updated:\*\*\s*([0-9]{4}-[0-9]{2}-[0-9]{2})/) else { return nil }
        return String(match.1)
    }()
}

/// The licenses the Gallery and the packages it's built from carry.
private struct LicensesView: View {
    var body: some View {
        Form {
            Section {
                LabeledContent("Gallery", value: "AGPL-3.0-only")
                LabeledContent("ForgeUI", value: "AGPL-3.0-only")
                LabeledContent("ForgeTokens", value: "MPL-2.0")
            } footer: {
                Text("The full texts are in the repository: LICENSE at its root for the Gallery and ForgeUI, and Packages/ForgeTokens/LICENSE for ForgeTokens. Everything else the Gallery uses is Apple's own frameworks and SF Symbols.")
            }
        }
        .navigationTitle("Licenses")
        .navigationBarTitleDisplayMode(.inline)
    }
}
