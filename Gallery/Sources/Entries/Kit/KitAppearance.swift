// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension KitEntries {
    static let appearance = GalleryEntry(
        id: "kit.appearance", name: "App Appearance",
        summary: "The person's accent and light or dark, set once at the root as values, so switching changes only the colors.",
        group: .formsAndInput, layer: .component,
        variants: [Variant("settings", "Appearance Settings")],
        states: [.full],
        rules: [53, 30, 32],
        builtFrom: [".appAppearance(_:)", "AppAppearance", ".tint(_:)", ".preferredColorScheme(_:)", "@Environment(\\.tintColor)",
                    "UIWindow.tintColor", "UIWindowScene.traitOverrides", "Binding.animation(_:)", "Picker"],
        usedIn: ["Gallery: Tune's Theme and Appearance", "Gallery: Settings › Appearance", "Thingforge: Settings › Appearance (Phase 1)"],
        whenToUse: "Any look a person chooses: the accent from a short named list, and Light, Dark or System. Apply it once at the scene's root with `.appAppearance(_:)`; views draw with `.tint` and the system's colors, and read `\\.tintColor` when an API needs the accent as a `Color`.",
        whenNotToUse: "Product colors (printer and job states, chart series, the heat scale): they stay ForgeTokens' whatever the accent. Never an `if` or `?:` between views on the accent or the color scheme, and never a free color wheel. The app icon is separate (`setAlternateIconName`).",
        motion: "The picker's binding carries `.animation()`, so SwiftUI's colors crossfade; the window's tint, for what UIKit draws, switches at once. Nothing moves, so Reduce Motion changes nothing here.",
        snippet: """
        @Observable @MainActor final class AppearanceSettings {
            var accent: Accent { didSet { defaults.set(accent.rawValue, forKey: "appearance.accent") } }
            var mode: Mode { didSet { defaults.set(mode.rawValue, forKey: "appearance.mode") } }
            var appearance: AppAppearance { AppAppearance(accent: accent.color, colorScheme: mode.colorScheme) }
        }

        WindowGroup { RootView().appAppearance(settings.appearance) }.environment(settings)

        Picker("Accent", selection: $settings.accent.animation()) { … }
        Picker("Appearance", selection: $settings.mode.animation()) { … }.pickerStyle(.segmented)
        """,
        stage: .fill(minHeight: 640), backdrop: .grouped, added: "2026-12-16", changed: "2026-12-16"
    ) { context in
        AppearanceStage(context: context)
    }
}

/// Settings › Appearance with a sample below it. The stage applies its choice to itself as
/// values, as `.appAppearance(_:)` does at the root, without the window bridge, so it never
/// changes the rest of the Gallery.
private struct AppearanceStage: View {
    let context: EntryContext
    @Environment(\.colorScheme) private var deviceScheme
    @State private var theme = GallerySettings.Theme.thingforge
    @State private var mode = GallerySettings.Appearance.device
    @State private var copies = 2
    @State private var notifies = true

    var body: some View {
        Form {
            Section {
                Picker(selection: $theme.animation()) {
                    ForEach(GallerySettings.Theme.allCases) { Text($0.name).tag($0) }
                } label: {
                    Label(context.text("Accent"), systemImage: "paintpalette")
                }
                .accessibilityIdentifier(context.id("accent"))
                Picker(selection: $mode.animation()) {
                    ForEach(GallerySettings.Appearance.allCases) { Text($0.name).tag($0) }
                } label: {
                    Label(context.text("Appearance"), systemImage: "circle.lefthalf.filled")
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier(context.id("mode"))
            } footer: {
                Text(context.text("Switching changes only the colors: the copies and the switch below keep their values."))
            }

            Section {
                Stepper(value: $copies, in: 1...9) {
                    LabeledContent(context.text("Copies"), value: copies, format: .number)
                }
                .accessibilityIdentifier(context.id("copies"))
                Toggle(context.text("Notify When Done"), isOn: $notifies)
                    .accessibilityIdentifier(context.id("notify"))
                ProgressView(value: 0.6) { Text(context.text("Printing")) }
                AccentSwatch()
                Button(context.text("Print"), systemImage: "printer") {}
                    .accessibilityIdentifier(context.id("print"))
            } header: {
                Text(context.text("Sample"))
            } footer: {
                Text(context.text("Thingforge is the app's own AccentColor, which leaves switches green; a chosen accent tints them too, as iOS does. Under Tune's System theme this stage can't show Thingforge's own accent: a tint can't be undone inside a tinted view. Set Tune to Thingforge to compare."))
            }
        }
        .galleryLook(GalleryLook(theme: theme))
        .environment(\.colorScheme, mode.colorScheme ?? deviceScheme)
        .formsStageHeight(560)
    }
}

/// A gradient from the accent, which needs it as a `Color`: read from `\.tintColor`.
private struct AccentSwatch: View {
    @Environment(\.tintColor) private var tintColor

    var body: some View {
        Capsule()
            .fill(LinearGradient(colors: [tintColor, tintColor.mix(with: .white, by: 0.5)], startPoint: .leading, endPoint: .trailing))
            .frame(height: Tokens.Spacing.s)
            .accessibilityHidden(true)
    }
}
