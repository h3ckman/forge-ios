// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import ForgeUI
import Sampo3DGeometry
import SwiftUI

/// An Original's sizes, set before it's built: a number per size its generator offers, the
/// manifest's line on each under them, Reset Sizes, and what the core finds wrong with the sizes
/// chosen, each with a symbol as well as a color (UI-42).
struct ModelSizesView: View {
    let original: BuiltOriginal
    @Bindable var work: ModelPageWork
    @Environment(\.displayUnits) private var units

    var body: some View {
        let fields = original.fields
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            Text("Sizes", tableName: "Discover", comment: "Model page: an Original's sizes, header")
                .font(.title3.bold())
                .accessibilityAddTraits(.isHeader)
            RowsCard {
                ForEach(fields) { field in
                    if case .number(let minimum?, let maximum?, let step, _, _) = field.kind {
                        let fallback = original.presetSizes[field.id] ?? minimum
                        NumberEntry(Text(verbatim: field.title), value: $work[value: field.id, default: fallback],
                                    in: minimum...maximum, step: step ?? Self.step(fallback), unit: "mm",
                                    fractionDigits: Self.fractionDigits(step ?? Self.step(fallback)))
                            .accessibilityHint(Text(verbatim: field.summary ?? ""))
                            .accessibilityIdentifier("model.size.\(field.id)")
                    }
                }
            }
            // Each size's line, under the card as the one hint was, in the sizes' order; VoiceOver
            // reads each as its row's hint.
            ForEach(fields.filter { $0.summary != nil }) { field in
                Text(verbatim: field.summary ?? "")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
            Button {
                work.values = original.presetSizes
            } label: {
                Label(String(localized: "Reset Sizes", table: "Discover", comment: "Model page: an Original's sizes back to their defaults"),
                      systemImage: "arrow.counterclockwise")
            }
            .actionButton(.secondary)
            .disabled(work.values == original.presetSizes)
            ForEach(original.findings(work.values), id: \.self) { finding in
                Label(GeneratorFindingMessage.text(for: finding, field: fields.first { finding.settings.contains($0.id) }, units: units),
                      systemImage: finding.isError ? "exclamationmark.triangle" : "info.circle")
                    .font(.footnote)
                    .foregroundStyle(finding.isError ? Tokens.Color.Status.critical : Tokens.Color.Status.warning)
            }
        }
        .accessibilityIdentifier("model.sizes")
    }

    /// The step for a size whose manifest gives none, from the preset's own size: twentieths of a
    /// millimeter between 0 and 1 (a first layer's thickness), tenths for a size with a fraction
    /// (a 5.2 mm hole), halves for the rest (a cone's 0 mm top included).
    static func step(_ size: Double) -> Double {
        if size > 0 && size < 1 { return 0.05 }
        return size.rounded() == size ? 0.5 : 0.1
    }

    static func fractionDigits(_ step: Double) -> Int { step < 0.1 ? 2 : (step < 1 ? 1 : 0) }
}
