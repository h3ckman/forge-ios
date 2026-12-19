// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import ForgeUI
import SwiftUI

/// Where else the model lives: its page at the source, the creator's links, and more from the
/// creator (the catalogs can't list a creator's models, so it's a link). Each opens in Safari.
struct ModelLinksCardView: View {
    let subject: ModelPageSubject

    var body: some View {
        if hasLinks {
            VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                Text("Links", tableName: "Discover", comment: "Model page: header")
                    .font(.title3.bold())
                    .accessibilityAddTraits(.isHeader)
                RowsCard {
                    if let page = subject.webPage {
                        link(String(localized: "Source Page", table: "Discover", comment: "Model page: a link to the model at its source"), page)
                    }
                    ForEach(subject.links, id: \.url) { link($0.title, $0.url) }
                    if let creator = subject.creator, let url = creator.url {
                        link(String(localized: "More from \(creator.name)", table: "Discover", comment: "Model page: a link to the creator's page"), url)
                    }
                }
            }
            .accessibilityIdentifier("model.links")
        }
    }

    private var hasLinks: Bool {
        subject.webPage != nil || !subject.links.isEmpty || subject.creator?.url != nil
    }

    private func link(_ title: String, _ url: URL) -> some View {
        Link(destination: url) {
            LabeledContent { EmptyView() } label: { Text(title) }
        }
        .buttonStyle(.linkRow(.web))
    }
}
