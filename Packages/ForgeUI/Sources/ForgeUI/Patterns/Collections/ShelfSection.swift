// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// The header a `ShelfSection` draws.
public enum ShelfHeaderStyle: String, CaseIterable, Identifiable, Sendable {
    /// The title and count, with See All at the trailing end.
    case seeAll
    /// The title itself opens the section, with a chevron after it.
    case titleLink
    public var id: String { rawValue }
}

/// A section of a page of shelves, as on Discover and Library's home: a header with its title,
/// a line under it, a count and See All, over a shelf of cards running edge to edge. The header
/// keeps the page's margins and the cards scroll out to the screen's edges. Cards zoom into
/// their pages with `CardLink`.
public struct ShelfSection<Data: RandomAccessCollection, Content: View>: View where Data.Element: Identifiable {
    private let title: Text
    private let subtitle: Text?
    private let count: Int?
    private let data: Data
    private let columns: Int
    private let rows: Int
    private let peeks: Bool
    private let paging: ShelfPaging
    private let headerStyle: ShelfHeaderStyle
    private let margin: CGFloat
    private let seeAll: (() -> Void)?
    private let content: (Data.Element) -> Content

    /// - Parameters:
    ///   - seeAll: Opens the whole section; no See All without it.
    ///   - margin: The page's side margin, which the header keeps and the cards start from.
    public init(_ title: Text, subtitle: Text? = nil, count: Int? = nil, _ data: Data, columns: Int = 2, rows: Int = 1,
                peeks: Bool = false, paging: ShelfPaging = .free, headerStyle: ShelfHeaderStyle = .seeAll,
                margin: CGFloat = Tokens.Spacing.l, seeAll: (() -> Void)? = nil,
                @ViewBuilder content: @escaping (Data.Element) -> Content) {
        self.title = title
        self.subtitle = subtitle
        self.count = count
        self.data = data
        self.columns = columns
        self.rows = rows
        self.peeks = peeks
        self.paging = paging
        self.headerStyle = headerStyle
        self.margin = margin
        self.seeAll = seeAll
        self.content = content
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            header.padding(.horizontal, margin)
            Shelf(data, columns: columns, rows: rows, peeks: peeks, paging: paging, content: content)
                .contentMargins(.horizontal, margin, for: .scrollContent)
        }
    }

    @ViewBuilder private var header: some View {
        if headerStyle == .titleLink, let seeAll {
            VStack(alignment: .leading, spacing: 0) {
                SectionTitleLink(title, count: count, action: seeAll)
                subtitle?.textRole(.body).font(.subheadline).foregroundStyle(.secondary)
            }
        } else {
            SectionHeader(title, subtitle: subtitle, count: count) {
                if let seeAll {
                    Button(action: seeAll) { SeeAllLabel() }
                }
            }
        }
    }
}
