// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import ForgeUI
import SwiftUI

/// Printing notes, with whether Thingforge printed the model to write them, and the creator's
/// instructions, collapsed to five lines.
struct ModelNotesView: View {
    let item: CatalogItem

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xl) {
            if !item.notes.isEmpty || item.testPrinted {
                VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                    Text("Printing Notes", tableName: "Discover", comment: "Model page: header")
                        .font(.title3.bold())
                        .accessibilityAddTraits(.isHeader)
                    if !item.notes.isEmpty {
                        GroupBox {
                            VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                                ForEach(item.notes, id: \.self) { Text($0) }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .groupBoxStyle(.card())
                    }
                    Text(item.testPrinted
                         ? String(localized: "Thingforge printed this and wrote these notes from that print.", table: "Discover",
                                  comment: "Model page: under the printing notes")
                         : String(localized: "Not test-printed by Thingforge yet: these notes describe the file.", table: "Discover",
                                  comment: "Model page: under the printing notes"))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .accessibilityIdentifier("model.notes")
            }
            if let instructions = item.instructions {
                VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                    Text("Instructions", tableName: "Discover", comment: "Model page: header")
                        .font(.title3.bold())
                        .accessibilityAddTraits(.isHeader)
                    ExpandableText(Text(instructions), lineLimit: 5,
                                   more: Text("More", tableName: "Discover", comment: "Model page: expands collapsed text"))
                }
                .accessibilityIdentifier("model.instructions")
            }
        }
    }
}
