// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import ForgeUI
import SwiftUI

/// An Original's sizes, set before it's built: a number per parameter, Reset Sizes, and what's
/// wrong with the sizes chosen, each with a symbol as well as a color (UI-42).
struct ModelSizesView: View {
    let recipe: ShapeRecipe
    @Bindable var work: ModelPageWork

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            Text("Sizes", tableName: "Discover", comment: "Model page: an Original's sizes, header")
                .font(.title3.bold())
                .accessibilityAddTraits(.isHeader)
            RowsCard {
                ForEach(recipe.parameters) { parameter in
                    NumberEntry(Text(parameter.title), value: $work[value: parameter.name, default: parameter.defaultValue],
                                in: parameter.min...parameter.max, step: parameter.step, unit: parameter.unit,
                                fractionDigits: parameter.step < 0.1 ? 2 : (parameter.step < 1 ? 1 : 0))
                        .accessibilityIdentifier("model.size.\(parameter.name)")
                }
            }
            Button {
                work.values = recipe.defaults
            } label: {
                Label(String(localized: "Reset Sizes", table: "Discover", comment: "Model page: an Original's sizes back to their defaults"),
                      systemImage: "arrow.counterclockwise")
            }
            .actionButton(.secondary)
            .disabled(work.values == recipe.defaults)
            let problems = recipe.problems(work.values)
            ForEach(problems, id: \.self) { problem in
                Label(problem, systemImage: "exclamationmark.triangle")
                    .font(.footnote)
                    .foregroundStyle(Tokens.Color.Status.critical)
            }
            if let description = recipe.parameters.compactMap(\.description).first {
                Text(description)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityIdentifier("model.sizes")
    }
}
