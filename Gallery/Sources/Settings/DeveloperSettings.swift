// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import TipKit

/// Settings › Developer: animation speed, overlays over the whole window, shortcuts for the
/// layouts that break most, resets for first-launch screens, and contact sheets.
struct DeveloperSettings: View {
    @Environment(GallerySettings.self) private var settings
    @Environment(DeveloperOptions.self) private var developer

    private enum Route: Hashable { case layoutChecks, firstLaunch, contactSheets }

    var body: some View {
        @Bindable var settings = settings
        @Bindable var developer = developer
        Form {
            Section {
                MotionSpeedControl(speed: $settings.motionSpeed, reduced: $settings.motionReduced)
            } header: {
                Text("Animation Speed")
            } footer: {
                Text("Slow plays our own animations five times slower, to watch them frame by frame. Reduced plays their Reduce Motion version. iOS's own motion follows the device.")
            }

            Section {
                Toggle(isOn: $developer.showsLayoutBounds) {
                    Label("Layout Bounds", systemImage: "square.dashed")
                }
                .accessibilityIdentifier("settings.developer.bounds")
                Toggle(isOn: $developer.showsSmallTapTargets) {
                    Label("Tap Targets Under 44 pt", systemImage: "hand.tap")
                }
                .accessibilityIdentifier("settings.developer.targets")
                Toggle(isOn: $developer.showsSafeAreas) {
                    Label("Safe Areas", systemImage: "rectangle.inset.filled")
                }
                .accessibilityIdentifier("settings.developer.safeAreas")
            } header: {
                Text("Overlays")
            } footer: {
                Text("Drawn over the whole window, sheets included, and refreshed twice a second. Layout Bounds outlines every element VoiceOver sees. Tap Targets fills buttons, links and adjustable controls smaller than 44 points in red, with their size. Safe Areas tints the window's safe area insets green.")
            }

            Section {
                NavigationLink(value: Route.layoutChecks) {
                    Label("Layout Checks", systemImage: "text.alignright")
                }
                .accessibilityIdentifier("settings.developer.layoutChecks")
                NavigationLink(value: Route.firstLaunch) {
                    Label("First Launch", systemImage: "sparkles")
                }
                .accessibilityIdentifier("settings.developer.firstLaunch")
                NavigationLink(value: Route.contactSheets) {
                    Label("Contact Sheets", systemImage: "photo.on.rectangle.angled")
                }
                .accessibilityIdentifier("settings.developer.contactSheetsPage")
            } header: {
                Text("More")
            } footer: {
                Text("Right to left, pseudo-language and registry ids; resets for tips and What's New; contact sheets of every group.")
            }
        }
        .navigationDestination(for: Route.self) { route in
            switch route {
            case .layoutChecks: DeveloperSubpage(title: "Layout Checks") { LayoutCheckSections() }
            case .firstLaunch: DeveloperSubpage(title: "First Launch") { FirstLaunchSection() }
            case .contactSheets: DeveloperSubpage(title: "Contact Sheets") { ContactSheetSection() }
            }
        }
        .navigationTitle("Developer")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// A Developer page one level down: a form with a title.
private struct DeveloperSubpage<Content: View>: View {
    let title: LocalizedStringResource
    @ViewBuilder let content: Content

    var body: some View {
        Form { content }
            .navigationTitle(Text(title))
            .navigationBarTitleDisplayMode(.inline)
    }
}

/// Settings › Developer › Layout Checks: shortcuts to the switches that break layouts most, and
/// registry ids on Browse's cards.
private struct LayoutCheckSections: View {
    @Environment(GallerySettings.self) private var settings
    @Environment(DeveloperOptions.self) private var developer

    var body: some View {
        @Bindable var developer = developer
        Section {
            Toggle(isOn: Binding(get: { settings.direction == .rightToLeft },
                                 set: { settings.direction = $0 ? .rightToLeft : .device })) {
                Label("Right to Left", systemImage: "text.alignright")
            }
            .accessibilityIdentifier("settings.developer.rtl")
            Toggle(isOn: Binding(get: { settings.language == .pseudo },
                                 set: { settings.language = $0 ? .pseudo : .english })) {
                Label("Pseudo-Language", systemImage: "character.bubble")
            }
            .accessibilityIdentifier("settings.developer.pseudo")
        } header: {
            Text("Direction and Language")
        } footer: {
            Text("Right to Left mirrors every page. Pseudo-Language accents and lengthens the sample text, to find clipped or hard-coded words. Both are the Appearance switches, set in one tap.")
        }

        Section {
            Toggle(isOn: $developer.showsRegistryIDs) {
                Label("Registry IDs on Cards", systemImage: "number")
            }
            .accessibilityIdentifier("settings.developer.ids")
        } header: {
            Text("Browse")
        } footer: {
            Text("Shows each entry's registry id on its card, the id that tests, pins and accessibility identifiers use.")
        }
    }
}

/// Settings › Developer › First Launch: resets for what the Gallery shows once.
private struct FirstLaunchSection: View {
    @AppStorage("resetTipsOnLaunch") private var resetTipsOnLaunch = false
    @AppStorage("lastOpened") private var lastOpened: String?

    var body: some View {
        Section {
            Button("Reset Tips", systemImage: "lightbulb") {
                resetTipsOnLaunch = true
                Task { await EnvironmentTip().resetEligibility() }
            }
            .disabled(resetTipsOnLaunch)
            .accessibilityIdentifier("settings.developer.resetTips")
            Button("Reset What's New", systemImage: "sparkles") {
                lastOpened = nil
            }
            .disabled(lastOpened == nil)
            .accessibilityIdentifier("settings.developer.resetWhatsNew")
        } header: {
            Text("First Launch")
        } footer: {
            Text("Reset Tips shows the environment bar's tip again now, and every tip on the next launch. Reset What's New forgets when the Gallery was last opened, so What's New shows on the next launch.")
        }
    }
}
