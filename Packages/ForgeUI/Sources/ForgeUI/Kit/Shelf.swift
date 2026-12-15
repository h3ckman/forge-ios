// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// A section's header: its title, a count, and a trailing action such as See All.
public struct SectionHeader<Trailing: View>: View {
    private let title: Text
    private let count: Int?
    private let trailing: Trailing

    public init(_ title: Text, count: Int? = nil, @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.count = count
        self.trailing = trailing()
    }

    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Tokens.Spacing.s) {
            title.textRole(.header).font(.title3.weight(.semibold)).accessibilityAddTraits(.isHeader)
            if let count {
                Text(count, format: .number).textRole(.number).font(.title3).foregroundStyle(.secondary).monospacedDigit()
            }
            Spacer(minLength: Tokens.Spacing.s)
            trailing.font(.body)
        }
    }
}

public extension SectionHeader where Trailing == EmptyView {
    init(_ title: Text, count: Int? = nil) { self.init(title, count: count) { EmptyView() } }
}

/// A horizontally scrolling row of cards that pages card by card, `columns` to a screen width.
public struct Shelf<Data: RandomAccessCollection, Content: View>: View where Data.Element: Identifiable {
    private let data: Data
    private let columns: Int
    private let content: (Data.Element) -> Content

    public init(_ data: Data, columns: Int = 2, @ViewBuilder content: @escaping (Data.Element) -> Content) {
        self.data = data
        self.columns = columns
        self.content = content
    }

    public var body: some View {
        ScrollView(.horizontal) {
            LazyHStack(alignment: .top, spacing: Tokens.Spacing.m) {
                ForEach(data) { element in
                    content(element)
                        .containerRelativeFrame(.horizontal, count: columns, spacing: Tokens.Spacing.m)
                        .scrollTransition(axis: .horizontal) { view, phase in
                            view.scaleEffect(phase.isIdentity ? 1 : 0.96).opacity(phase.isIdentity ? 1 : 0.8)
                        }
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.viewAligned)
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
    }
}
