// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// Under the Slicer row after a switch: each choice the new slicer has only something like, and each
/// setting it hasn't. The settings both slicers share stay, so they aren't named.
struct PlateSlicerChangeView: View {
    let change: SlicerChange

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
            Text("Changed for \(change.slicer)", tableName: "Plate", comment: "Plate: over what a switch to another slicer changed; the slicer's name")
                .fontWeight(.semibold)
            ForEach(change.replacements, id: \.self) { replacement in
                Text(Self.words(for: replacement))
            }
            ForEach(change.droppedSettings, id: \.self) { setting in
                Text("Not kept: \(setting)", tableName: "Plate", comment: "Plate: a setting the new slicer doesn't have; its name")
            }
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("plate.inspector.slicer-change")
    }

    static func words(for replacement: SlicerChange.Replacement) -> String {
        switch (replacement.kind, replacement.to) {
        case (.printer, let to?):
            String(localized: "Printer Profile: \(to) instead of \(replacement.from)", table: "Plate", comment: "Plate: a switch to another slicer changed the printer profile; the new one, the old one")
        case (.process, let to?):
            String(localized: "Process: \(to) instead of \(replacement.from)", table: "Plate", comment: "Plate: a switch to another slicer changed the process; the new one, the old one")
        case (.filament, let to?):
            String(localized: "Filament: \(to) instead of \(replacement.from)", table: "Plate", comment: "Plate: a switch to another slicer changed the filament; the new one, the old one")
        case (_, nil):
            String(localized: "Nothing like \(replacement.from): choose one", table: "Plate", comment: "Plate: the new slicer has no printer, process or filament like the old one; its name")
        }
    }
}
