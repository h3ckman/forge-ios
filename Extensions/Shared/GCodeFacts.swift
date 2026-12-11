// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import GCodeKit

/// What a slicer wrote about a G-code file, as one or two short lines: time, weight and
/// length of filament; layers, layer height and the slicer. Quick Look and the app's G-code view.
enum GCodeFacts {
    static func lines(_ m: GCodeDocument.Metadata) -> [String] {
        var parts: [String] = []
        if let duration = m.estimatedDuration {
            parts.append(duration.formatted(.units(allowed: [.hours, .minutes], width: .abbreviated)))
        }
        if let grams = m.filamentGrams, grams > 0 {
            parts.append(String(localized: "\(grams.formatted(.number.precision(.fractionLength(0...1)))) g"))
        }
        if let mm = m.filamentMillimeters, mm > 0 {
            parts.append(String(localized: "\((mm / 1000).formatted(.number.precision(.fractionLength(2)))) m filament"))
        }
        var lines: [String] = []
        if !parts.isEmpty { lines.append(parts.joined(separator: " · ")) }
        var detail: [String] = []
        if let layers = m.layerCount { detail.append(String(localized: "\(layers) layers")) }
        if let height = m.layerHeight { detail.append(String(localized: "\(height.formatted(.number.precision(.fractionLength(2)))) mm layers")) }
        if let generator = m.generator { detail.append(generator) }
        if !detail.isEmpty { lines.append(detail.joined(separator: " · ")) }
        return lines
    }
}
