// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import GCodeKit
import GCodeKitUI
import SwiftUI

/// What the G-code's colors mean, for the coloring shown: each line type's color and name, each
/// tool's filament, or the scale from low to high. In a popover, a sheet on iPhone.
struct GCodeColorKeyView: View {
    let coloring: GCodePreview.Coloring
    let palette: GCodePreview.Palette
    /// The filament colors the slicer wrote, one per tool.
    let filamentColors: [String]
    let showsTravelMoves: Bool
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    switch coloring {
                    case .feature:
                        ForEach(GCodeDocument.Feature.allKnown, id: \.rawValue) { feature in
                            swatch(palette[feature]) { Text(feature.localizedName) }
                        }
                    case .tool:
                        ForEach(Array(toolColors.enumerated()), id: \.offset) { index, color in
                            swatch(color) { Text("Tool \(index + 1)", tableName: "Plate", comment: "G-code key: a tool, counted from 1") }
                        }
                    default:
                        scale
                    }
                } header: {
                    Text(coloring.localizedName)
                }
                if showsTravelMoves {
                    Section {
                        swatch(palette.travel) { Text("Travel Moves", tableName: "Plate", comment: "G-code key: moves without extruding") }
                    }
                }
            }
            .navigationTitle(Text("Key", tableName: "Plate", comment: "G-code: what the colors mean"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .frame(minWidth: 280, idealWidth: 320, minHeight: 360)
    }

    private var toolColors: [Color] {
        let named = filamentColors.compactMap(Self.color(slicerHex:))
        return named.isEmpty ? palette.tools : named
    }

    /// The gradient the measured colorings use, from the lowest value in the file to the highest.
    private var scale: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
            LinearGradient(colors: palette.gradient, startPoint: .leading, endPoint: .trailing)
                .frame(height: Tokens.Spacing.m)
                .clipShape(.capsule)
                .accessibilityHidden(true)
            HStack {
                Text("Low", tableName: "Plate", comment: "G-code key: the scale's low end")
                Spacer()
                Text("High", tableName: "Plate", comment: "G-code key: the scale's high end")
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    private func swatch(_ color: Color, @ViewBuilder name: () -> Text) -> some View {
        Label {
            name()
        } icon: {
            Image(systemName: "circle.fill").foregroundStyle(color)
        }
    }

    /// `#RRGGBB` as slicers write filament colors.
    static func color(slicerHex text: String) -> Color? {
        var digits = text.trimmingCharacters(in: .whitespaces)
        if digits.hasPrefix("#") { digits.removeFirst() }
        guard digits.count == 6, let value = UInt32(digits, radix: 16) else { return nil }
        return Color(.sRGB, red: Double((value >> 16) & 0xFF) / 255, green: Double((value >> 8) & 0xFF) / 255,
                     blue: Double(value & 0xFF) / 255)
    }
}
