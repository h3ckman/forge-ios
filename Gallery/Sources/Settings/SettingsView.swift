// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// The Gallery's Settings: Appearance, App Icon, Developer and About, in native forms. It opens
/// from the gear in Browse's toolbar and from the bottom of the sidebar on iPad.
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(GallerySettings.self) private var settings
    @State private var icon = AppIconChoice.current
    @State private var account = SampleAccount()

    var body: some View {
        NavigationStack {
            Form {
                AccountSection(account: account)

                Section {
                    NavigationLink {
                        AppearanceSettings()
                    } label: {
                        IconTileRow(Text("Appearance"), value: Text(verbatim: settings.summary),
                                    systemImage: "circle.lefthalf.filled", color: .blue)
                            .lineLimit(1)
                    }
                    .accessibilityIdentifier("settings.appearance")
                    NavigationLink {
                        AppIconSettings(choice: $icon)
                    } label: {
                        IconTileRow(Text("App Icon"), value: Text(icon.name), systemImage: "app.badge", color: .orange)
                    }
                    .accessibilityIdentifier("settings.appIcon")
                } footer: {
                    Text("Appearance holds Tune's switches; they apply to every page, live.")
                }

                TryItSettingsSection()

                Section {
                    NavigationLink {
                        DeveloperSettings()
                    } label: {
                        IconTileRow(Text("Developer"), systemImage: "wrench.and.screwdriver.fill", color: .gray)
                    }
                    .accessibilityIdentifier("settings.developer")
                } footer: {
                    Text("Overlays, animation speed, resets and contact sheets, for checking screens.")
                }

                Section {
                    NavigationLink {
                        AboutSettings()
                    } label: {
                        IconTileRow(Text("About"), value: Text(verbatim: AboutSettings.version), systemImage: "info", color: .gray)
                    }
                    .accessibilityIdentifier("settings.about")
                }
            }
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { dismiss() }
                }
            }
        }
    }
}

#Preview("Settings") {
    SettingsView()
        .environment(GallerySettings(defaults: UserDefaults(suiteName: "preview.settings")!))
        .environment(DeveloperOptions())
}
