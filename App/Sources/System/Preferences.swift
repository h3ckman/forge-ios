// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// The person's choices for how the whole app looks and counts, kept in the app's defaults
/// and applied once at the root (`appPreferences()`). Settings changes them; every screen reads
/// them from the environment.
enum Preferences {
    static let appearanceKey = "preferences.appearance"
    static let temperatureKey = "preferences.units.temperature"
    static let lengthKey = "preferences.units.length"
    /// The material a new plate starts with, such as "PLA" (`ProfileMatching`); absent means
    /// the printer's loaded material, then PLA.
    static let defaultMaterialKey = "preferences.defaultMaterial"
}

extension View {
    /// Applies the person's appearance and units to the whole app (UI-53). Once, at the root.
    func appPreferences() -> some View {
        modifier(AppPreferences())
    }
}

private struct AppPreferences: ViewModifier {
    @AppStorage(Preferences.appearanceKey) private var appearance = AppearanceChoice.system
    @AppStorage(Preferences.temperatureKey) private var temperature = TemperatureChoice.automatic
    @AppStorage(Preferences.lengthKey) private var length = LengthChoice.automatic
    @Environment(\.locale) private var locale

    func body(content: Content) -> some View {
        content
            .appAppearance(AppAppearance(colorScheme: appearance.colorScheme))
            .environment(\.displayUnits, DisplayUnits(temperature: temperature, length: length, locale: locale))
    }
}
