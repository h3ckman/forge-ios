// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// Thingforge's heat scale, cold to hot (forge's `brand.temperature` tokens: steel, gray,
/// bronze, ember), for temperatures and anything that heats. A product color, apart from the
/// accent (rule 32).
public enum HeatScale {
    /// The scale's colors, cold to hot.
    public static var colors: [Color] { Tokens.Brand.Temperature.all.map { Color($0) } }

    /// The color for a temperature as a fraction of its target: 0 cold, 1 at the target and above.
    public static func color(at fraction: Double) -> Color {
        let stops = Tokens.Brand.Temperature.all
        let index = Int((min(max(fraction, 0), 1) * Double(stops.count - 1)).rounded())
        return Color(stops[index])
    }
}
