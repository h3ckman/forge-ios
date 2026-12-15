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
                        SettingsRow("Appearance", systemImage: "circle.lefthalf.filled", color: .blue) {
                            Text(verbatim: settings.summary)
                        }
                    }
                    .accessibilityIdentifier("settings.appearance")
                    NavigationLink {
                        AppIconSettings(choice: $icon)
                    } label: {
                        SettingsRow("App Icon", systemImage: "app.badge", color: .orange) {
                            Text(icon.name)
                        }
                    }
                    .accessibilityIdentifier("settings.appIcon")
                } footer: {
                    Text("Appearance holds the Environment sheet's switches; they apply to every page, live.")
                }

                Section {
                } header: {
                    Text("Opening entries")
                }

                Section {
                    NavigationLink {
                        DeveloperSettings()
                    } label: {
                        SettingsRow("Developer", systemImage: "wrench.and.screwdriver.fill", color: .gray) { EmptyView() }
                    }
                    .accessibilityIdentifier("settings.developer")
                } footer: {
                    Text("Overlays, animation speed, resets and contact sheets, for checking screens.")
                }

                Section {
                    NavigationLink {
                        AboutSettings()
                    } label: {
                        SettingsRow("About", systemImage: "info", color: .gray) {
                            Text(verbatim: AboutSettings.version)
                        }
                    }
                    .accessibilityIdentifier("settings.about")
                }
            }
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", systemImage: "checkmark") { dismiss() }
                }
            }
        }
    }
}

/// A Settings row: a full-color tile for what the section is (rule 36), its name, and its
/// current value when it has one.
struct SettingsRow<Value: View>: View {
    let title: LocalizedStringResource
    let systemImage: String
    let color: Color
    @ViewBuilder let value: Value

    init(_ title: LocalizedStringResource, systemImage: String, color: Color, @ViewBuilder value: () -> Value) {
        self.title = title
        self.systemImage = systemImage
        self.color = color
        self.value = value()
    }

    var body: some View {
        LabeledContent {
            value.lineLimit(1)
        } label: {
            Label {
                Text(title)
            } icon: {
                IconTile(systemImage: systemImage, color: color, size: .small)
            }
        }
    }
}

#Preview("Settings") {
    SettingsView()
        .environment(GallerySettings(defaults: UserDefaults(suiteName: "preview.settings")!))
        .environment(DeveloperOptions())
}
