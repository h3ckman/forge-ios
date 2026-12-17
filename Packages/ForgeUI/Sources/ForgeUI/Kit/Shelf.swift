// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// A section's header: its title, an optional line under it, a count, and a trailing action
/// such as See All.
public struct SectionHeader<Trailing: View>: View {
    private let title: Text
    private let subtitle: Text?
    private let count: Int?
    private let trailing: Trailing
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(_ title: Text, count: Int? = nil, @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.subtitle = nil
        self.count = count
        self.trailing = trailing()
    }

    /// A header with a line under the title that says why the section is there ("Picked for
    /// your Ender 3 Pro").
    public init(_ title: Text, subtitle: Text?, count: Int? = nil, @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.subtitle = subtitle
        self.count = count
        self.trailing = trailing()
    }

    public var body: some View {
        // The trailing control goes under the title at the accessibility sizes (rule 44).
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Tokens.Spacing.xs))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Tokens.Spacing.s))
        return layout {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                HStack(alignment: .firstTextBaseline, spacing: Tokens.Spacing.s) {
                    title.textRole(.header).font(.title3.weight(.semibold)).accessibilityAddTraits(.isHeader)
                    if let count {
                        Text(count, format: .number).textRole(.number).font(.title3).foregroundStyle(.secondary).monospacedDigit()
                    }
                }
                if let subtitle {
                    subtitle.textRole(.body).font(.subheadline).foregroundStyle(.secondary)
                }
            }
            if !typeSize.isAccessibilitySize { Spacer(minLength: Tokens.Spacing.s) }
            trailing.font(.body)
        }
    }
}

public extension SectionHeader where Trailing == EmptyView {
    init(_ title: Text, count: Int? = nil) { self.init(title, count: count) { EmptyView() } }
    init(_ title: Text, subtitle: Text?, count: Int? = nil) { self.init(title, subtitle: subtitle, count: count) { EmptyView() } }
}

/// The words for a section's See All, for a `Button` or a `NavigationLink`.
public struct SeeAllLabel: View {
    public init() {}

    public var body: some View {
        Text("See All", bundle: .module, comment: "Opens the whole of a section").textRole(.button)
    }
}

/// A section header whose title is itself the way in, with a chevron after it, as in Books
/// and Maps: for a section where See All would crowd a long title.
public struct SectionTitleLink: View {
    private let title: Text
    private let count: Int?
    private let action: () -> Void

    public init(_ title: Text, count: Int? = nil, action: @escaping () -> Void) {
        self.title = title
        self.count = count
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(alignment: .firstTextBaseline, spacing: Tokens.Spacing.xs) {
                title.textRole(.header).font(.title3.weight(.semibold)).foregroundStyle(.primary)
                if let count {
                    Text(count, format: .number).textRole(.number).font(.title3).foregroundStyle(.secondary).monospacedDigit()
                }
                Image(systemName: "chevron.forward")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: Tokens.Size.hitTarget)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityAddTraits(.isHeader)
    }
}

/// How a shelf settles when it's flicked.
public enum ShelfPaging: String, CaseIterable, Identifiable, Sendable {
    /// Scrolls freely and settles on a card's edge.
    case free
    /// Moves one card per swipe, for a few big cards such as a featured row.
    case byOne
    public var id: String { rawValue }
}

/// A horizontally scrolling row of cards that pages card by card, `columns` to a screen width.
/// With `rows` above 1 it stacks that many cards in each column (a shelf of rows, as in Music);
/// with `peeks` the next column shows at the edge, so people see there's more.
public struct Shelf<Data: RandomAccessCollection, Content: View>: View where Data.Element: Identifiable {
    private let data: Data
    private let columns: Int
    private let rows: Int
    private let peeks: Bool
    private let paging: ShelfPaging
    private let content: (Data.Element) -> Content
    @Environment(\.forgeMotion) private var motion

    public init(_ data: Data, columns: Int = 2, rows: Int = 1, peeks: Bool = false, paging: ShelfPaging = .free,
                @ViewBuilder content: @escaping (Data.Element) -> Content) {
        self.data = data
        self.columns = max(1, columns)
        self.rows = max(1, rows)
        self.peeks = peeks
        self.paging = paging
        self.content = content
    }

    public var body: some View {
        ScrollView(.horizontal) {
            LazyHStack(alignment: .top, spacing: Tokens.Spacing.m) {
                if rows == 1 {
                    ForEach(data) { element in
                        column { content(element) }
                    }
                } else {
                    ForEach(stacks, id: \.self) { range in
                        column {
                            VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                                ForEach(elements[range]) { content($0) }
                            }
                        }
                    }
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(paging == .byOne ? .viewAligned(limitBehavior: .alwaysByOne) : .viewAligned)
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
    }

    private var elements: [Data.Element] { Array(data) }

    /// The index ranges of each column when a column stacks several rows.
    private var stacks: [Range<Int>] {
        stride(from: 0, to: data.count, by: rows).map { $0..<min($0 + rows, data.count) }
    }

    /// A column a `columns`th of the width; with `peeks`, a quarter of a column less, so the
    /// next one shows at the edge. Cards shrink and fade a little as they leave; with Reduce
    /// Motion they only fade (rule 39).
    private func column(@ViewBuilder _ content: () -> some View) -> some View {
        let reduced = motion.reduced
        return content()
            .containerRelativeFrame(.horizontal, count: peeks ? columns * 4 + 1 : columns, span: peeks ? 4 : 1,
                                    spacing: Tokens.Spacing.m)
            .scrollTransition(axis: .horizontal) { view, phase in
                view.scaleEffect(phase.isIdentity || reduced ? 1 : 0.96).opacity(phase.isIdentity ? 1 : 0.8)
            }
    }
}
