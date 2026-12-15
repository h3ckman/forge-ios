// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

// The identity pickers' looks, as styles on iOS's own controls: each choice is a `Button` (so
// it keeps the system's press handling, keyboard, pointer and VoiceOver behavior) restyled
// through `ButtonStyle`, and the compact color choice is `Picker` with the palette style.

/// A color swatch: the color in a circle, ringed when selected, dimmed while pressed.
struct SwatchButtonStyle: ButtonStyle {
    let color: IdentityColor
    let isSelected: Bool
    let side: Double

    func makeBody(configuration: Configuration) -> some View {
        Circle()
            .fill(color.color.gradient)
            .padding(Tokens.Spacing.xs)
            .overlay {
                if isSelected { Circle().strokeBorder(.secondary, lineWidth: 3) }
            }
            .frame(width: side, height: side)
            .opacity(configuration.isPressed ? 0.6 : 1)
            .contentShape(.circle)
    }
}

/// A glyph in a gray circle, filled with the thing's color once chosen.
struct GlyphButtonStyle: ButtonStyle {
    let fill: Color
    let isSelected: Bool
    let side: Double

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .labelStyle(.iconOnly)
            .font(.system(size: side * 0.42, weight: .medium))
            .foregroundStyle(isSelected ? AnyShapeStyle(.white) : AnyShapeStyle(.secondary))
            .frame(width: side, height: side)
            .background(isSelected ? AnyShapeStyle(fill.gradient) : AnyShapeStyle(.fill.tertiary), in: .circle)
            .opacity(configuration.isPressed ? 0.6 : 1)
            .contentShape(.circle)
    }
}

/// The curated colors as iOS's own palette picker: one row of tinted circles that the system
/// draws, selects and speaks. For compact places: a context menu's Color submenu, a toolbar
/// menu, a single form row. The editor's grid is `IdentityColorPicker`.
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
