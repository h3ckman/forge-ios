// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import ForgeUI
import SwiftUI

/// A story at the top of Discover as a full-bleed editorial card, as App Store's Today draws
/// them: the eyebrow (the story's kicker, or the source it's featured on), the headline and a
/// line of summary, over the model's picture.
struct DiscoverHeroCardView: View {
    let story: CatalogStory
    let model: DiscoverModel
    @State private var artAspect: CGFloat = 16 / 10

    var body: some View {
        EditorialCard(eyebrow: Text(verbatim: eyebrow), headline: Text(verbatim: story.title), summary: Text(verbatim: story.body)) {
            // The art fills the card at whatever height its words give it: at the accessibility
            // sizes the card grows past 16:10, and `CatalogArtwork` fits to the aspect it's given.
            Color.clear
                .onGeometryChange(for: CGFloat.self) { $0.size.height > 0 ? $0.size.width / $0.size.height : 16 / 10 } action: {
                    artAspect = $0
                }
                .overlay { CatalogArtwork(item: story.item, model: model, aspect: artAspect, drawsSymbol: false) }
        }
    }

    private var eyebrow: String {
        if let kicker = story.kicker { return kicker }
        let source = model.source(story.item.source)?.name ?? ""
        return String(localized: "Featured on \(source)", table: "Discover", comment: "A hero card's eyebrow: the source it's from")
    }
}
