// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import ForgeUI
import SwiftUI

/// A catalog model as a card: its picture, name, who made it, then its marks: whether it fits
/// the printer, its license, and whether a source says it was made with AI. A recent project
/// shows what's in it instead, with no marks. It's a card's label: callers put it in a
/// `CardLink` or a `Button` with `.buttonStyle(.card)`.
struct CatalogModelCardView: View {
    let item: CatalogItem
    let model: DiscoverModel

    var body: some View {
        ModelCard(title: Text(verbatim: item.title), source: Text(verbatim: source), fit: nil, marks: marks) {
            CatalogArtwork(item: item, model: model)
        }
    }

    private var source: String {
        if item.source == .recent { return item.summary ?? "" }
        return item.creator?.name ?? model.source(item.source)?.name ?? ""
    }

    private var marks: [CardMark] {
        guard item.source != .recent else { return [] }
        var marks: [CardMark] = []
        if let bed = model.bed, let fit = CatalogFitMark.mark(model.fit(item.printSize), printer: bed.name) {
            marks.append(fit)
        }
        marks.append(item.license.isPublicDomain
            ? CardMark(id: "license", title: Text("Public Domain", tableName: "Discover", comment: "Card mark: the license"),
                       systemImage: "checkmark.seal")
            : CardMark(id: "license", title: Text(verbatim: item.license.name), systemImage: "c.circle"))
        if item.flags.contains(.aiGenerated) {
            marks.append(CardMark(id: "ai", title: Text("Made with AI", tableName: "Discover", comment: "Card mark: a source says AI made it"),
                                  systemImage: "sparkles"))
        }
        return marks
    }
}
