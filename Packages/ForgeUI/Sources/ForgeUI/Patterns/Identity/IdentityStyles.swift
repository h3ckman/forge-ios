// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

// The compact color choice is iOS's `Picker` in the palette style; the editor's grids are
// `Button`s in `SwatchButtonStyle` and `GlyphButtonStyle` (`Kit/Styles/ButtonStyles.swift`).

/// The curated colors as iOS's own palette picker: one row of tinted circles that the system
/// draws, selects and speaks. For menus: a context menu's Color submenu, a toolbar menu. Inline,
/// iOS draws a palette as a segmented row that drops the colors, so a form row and the editor
/// use the grid, `IdentityColorPicker`.
public struct IdentityColorPalette: View {
    @Binding private var selection: IdentityColor
    private let label: Text

    public init(_ label: Text, selection: Binding<IdentityColor>) {
        self.label = label
        _selection = selection
    }

    public var body: some View {
        Picker(selection: $selection) {
            ForEach(IdentityColor.allCases) { color in
                Label { Text(color.name) } icon: { Image(systemName: "circle.fill") }
                    .tint(color.color)
                    .tag(color)
            }
        } label: {
            label
        }
        .pickerStyle(.palette)
        .sensoryFeedback(.selection, trigger: selection)
    }
}
