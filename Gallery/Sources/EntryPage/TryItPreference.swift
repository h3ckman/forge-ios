// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// How whole-screen entries (`stage: .screen`) open live. On the stage they're a picture: live
/// inside the Gallery's own navigation, their bars and titles would join the Gallery's. Try It
/// runs one in Full Screen, growing out of the stage and shrinking back on close.
@Observable @MainActor final class TryItPreference {
    enum Style: String, CaseIterable, Identifiable {
        /// A large glass play button, labeled Try It, centered on the picture.
        case tryIt
        /// A small glass button in the stage's corner.
        case cornerButton
        /// Opening the entry from a card runs it live in Full Screen at once.
        case openDirectly

        var id: String { rawValue }
        var name: LocalizedStringResource {
            switch self {
            case .tryIt: "Try It"
            case .cornerButton: "Corner button"
            case .openDirectly: "Open directly"
            }
        }
    }

    var style: Style { didSet { defaults.set(style.rawValue, forKey: Key.style) } }
    /// Full Screen grows out of the stage and shrinks back into it; off, it slides up.
    var zooms: Bool { didSet { defaults.set(zooms, forKey: Key.zooms) } }

    @ObservationIgnored private let defaults: UserDefaults

    private enum Key {
        static let style = "gallery.tryIt.style"
        static let zooms = "gallery.tryIt.zooms"
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        style = defaults.string(forKey: Key.style).flatMap(Style.init(rawValue:)) ?? .tryIt
        zooms = defaults.object(forKey: Key.zooms) as? Bool ?? true
    }
}

/// The Try It choices, as a section for Settings.
struct TryItSettingsSection: View {
    @Environment(TryItPreference.self) private var preference

    var body: some View {
        @Bindable var preference = preference
        Section {
            Picker(selection: $preference.style) {
                ForEach(TryItPreference.Style.allCases) { Text($0.name).tag($0) }
            } label: {
                Label("Whole-screen entries", systemImage: "play.rectangle")
            }
            .accessibilityIdentifier("settings.try-it.style")
            Toggle(isOn: $preference.zooms) {
                Label("Zoom from the stage", systemImage: "arrow.up.left.and.arrow.down.right")
            }
            .accessibilityIdentifier("settings.try-it.zooms")
        } header: {
            Text("Try It")
        } footer: {
            Text(footer)
        }
    }

    private var footer: LocalizedStringResource {
        switch preference.style {
        case .tryIt:
            "Tab bars, split views, navigation and presentations show on the stage as a picture. Tap it to run the entry live, full screen."
        case .cornerButton:
            "Tab bars, split views, navigation and presentations show on the stage as a picture, with a small button in its corner that runs the entry live, full screen."
        case .openDirectly:
            "Opening a tab bar, split view, navigation or presentation entry runs it live, full screen, at once. Close it for its stage and About."
        }
    }
}
