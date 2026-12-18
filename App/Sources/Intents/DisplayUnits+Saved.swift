// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

extension DisplayUnits {
    /// The units the person chose in Settings, read from the app's defaults, for what's drawn
    /// outside a view tree: Siri's snippets.
    static func saved(in defaults: UserDefaults = .standard) -> DisplayUnits {
        DisplayUnits(temperature: defaults.string(forKey: Preferences.temperatureKey).flatMap(TemperatureChoice.init(rawValue:)) ?? .automatic,
                     length: defaults.string(forKey: Preferences.lengthKey).flatMap(LengthChoice.init(rawValue:)) ?? .automatic)
    }
}
