// SPDX-License-Identifier: AGPL-3.0-only
import GCodeKit
import GCodeKitUI
import SwiftUI
import ForgeUI

/// SlicerKit's G-code palette with every color from Forge's design tokens, keyed by
/// GCodeKit's feature names, on the dark canvas desktop slicers use (docs/features/workspace.md).
/// Shared by the Workspace's Preview mode and the Quick Look extensions.
enum ForgeGCodePalette {
    static let canvasBackground = Color(white: 0.12)

    static let dark: GCodePreview.Palette = {
        var palette = GCodePreview.Palette.standard
        palette.features = Dictionary(uniqueKeysWithValues: Tokens.GCode.Feature.byName.map {
            (GCodeDocument.Feature(rawValue: $0.key), Color($0.value))
        })
        palette.otherFeature = Color(Tokens.GCode.otherFeature)
        palette.travel = Color(Tokens.GCode.travel)
        palette.toolMarker = Color(Tokens.GCode.toolMarker)
        palette.background = canvasBackground
        palette.bed = Color(white: 0.4)
        return palette
    }()

    /// The token color of a feature, as sRGB components, for drawing without SwiftUI.
    static func rgb(_ feature: GCodeDocument.Feature) -> SIMD3<Double> {
        let color = Tokens.GCode.Feature.byName[feature.rawValue] ?? Tokens.GCode.otherFeature
        return SIMD3(color.red, color.green, color.blue)
    }
}
