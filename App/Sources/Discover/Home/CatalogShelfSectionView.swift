// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// A shelf with its header, as the kit's `ShelfSection` lays it out, composed from its public
/// parts so See All is a value link (SWIFTUI-41): `ShelfSection` takes See All as a closure,
/// and the tab's stack has no path to append to. The header keeps the page's margin; the cards
/// scroll out to the screen's edges.
struct CatalogShelfSectionView<Data: RandomAccessCollection, Card: View>: View where Data.Element: Identifiable {
    let title: Text
    var subtitle: Text?
    var count: Int?
    var seeAll: CatalogRoute?
    /// See All that leaves the stack (Continue's, into Library), in place of a value link.
    var seeAllAction: (() -> Void)?
    let data: Data
    let columns: Int
    var rows = 1
    let margin: CGFloat
    @ViewBuilder let card: (Data.Element) -> Card

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            SectionHeader(title, subtitle: subtitle, count: count) {
                if let seeAll {
                    NavigationLink(value: seeAll) { SeeAllLabel() }
                } else if let seeAllAction {
                    Button(action: seeAllAction) { SeeAllLabel() }
                }
            }
            .padding(.horizontal, margin)
            Shelf(data, columns: columns, rows: rows, peeks: true, content: card)
                .contentMargins(.horizontal, margin, for: .scrollContent)
        }
    }
}
