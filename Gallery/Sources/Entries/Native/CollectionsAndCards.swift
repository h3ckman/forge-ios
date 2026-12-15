// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// The native entries in this group: iOS's own controls, as Apple ships them (`docs/gallery.md`).
enum CollectionsAndCardsEntries {
    static let all: [GalleryEntry] = [lazyGrids, shelves]

    static let lazyGrids = GalleryEntry(
        id: "native.lazy-grids", name: "Lazy grids", summary: "Model tiles in columns that fit the window.",
        group: .collectionsAndCards, layer: .native,
        variants: [Variant("adaptive", "Adaptive"), Variant("fixed", "Fixed Columns")],
        states: [.full, .empty, .loading, .error],
        controls: [.items, .count("columns", "Columns (fixed)", 2...4, initial: 2), .textLength],
        rules: [3, 13, 22, 38],
        builtFrom: ["LazyVGrid", "GridItem(.adaptive(minimum:))", "GridItem(.flexible())", "ConcentricRectangle",
                    ".matchedTransitionSource(id:in:)", ".navigationTransition(.zoom(sourceID:in:))"],
        usedIn: ["Projects", "Discover", "Captures"],
        whenToUse: "For things people recognise by their picture: models, captures, catalogue results. Adaptive columns fit two on an iPhone and more as the window widens, with no size-class code.",
        whenNotToUse: "Not for things read by name or status, like printers or print history; use a list. Not for a handful of items in a row; use a shelf.",
        motion: "A tile grows into its page with the zoom transition and shrinks back on the way out. With Reduce Motion the page fades in.",
        snippet: """
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150))]) {
            ForEach(models) { model in
                NavigationLink(value: model) { ModelTile(model) }
                    .matchedTransitionSource(id: model.id, in: zoom)
            }
        }
        """,
        stage: .screen
    ) { context in
        GridStage(context: context)
    }

    static let shelves = GalleryEntry(
        id: "native.shelves", name: "Scrolling shelves", summary: "A row of cards that scrolls sideways and settles on a card.",
        group: .collectionsAndCards, layer: .native,
        variants: [Variant("view-aligned", "View Aligned"), Variant("paging", "Paging"), Variant("transitions", "Scroll Transitions")],
        states: [.full, .empty, .loading],
        controls: [.items, .textLength],
        rules: [13, 22, 38, 39],
        builtFrom: ["ScrollView(.horizontal)", ".scrollTargetLayout()", ".scrollTargetBehavior(.viewAligned)",
                    ".scrollTargetBehavior(.paging)", ".containerRelativeFrame(_:count:span:spacing:)", ".scrollTransition",
                    ".scrollPosition(id:)"],
        usedIn: ["Discover (Featured, New)", "Projects (Recent)"],
        whenToUse: "For a short, browsable set inside a longer page: featured models, recent projects. View aligned shows the next card peeking in; paging shows one big card at a time. In the app, use the kit's Shelf, which is built from these.",
        whenNotToUse: "Not for the main content of a screen (use a grid), and not for more than about twenty items. Keep scroll transitions subtle; motion tied to scrolling must explain something.",
        motion: "Cards track the finger and settle on a card's edge. Scroll transitions shrink and dim cards as they leave; with Reduce Motion they only dim.",
        snippet: """
        ScrollView(.horizontal) {
            LazyHStack(spacing: 12) {
                ForEach(models) { ModelCard($0)
                    .containerRelativeFrame(.horizontal, count: 5, span: 2, spacing: 12) }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.viewAligned)
        """,
        stage: .inline(minHeight: 320)
    ) { context in
        ShelfStage(context: context)
    }
}

// MARK: - Lazy grids

private struct GridStage: View {
    let context: EntryContext
    @Namespace private var zoom

    var body: some View {
        let items = ListSamples.items(context.listsRowCount(context.itemCount))
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: columns, spacing: Tokens.Spacing.m) {
                    ForEach(items) { item in
                        NavigationLink(value: item) {
                            GridTile(item: item, context: context)
                        }
                        .buttonStyle(.plain)
                        .matchedTransitionSource(id: item.id, in: zoom)
                        .accessibilityIdentifier(context.id("tile.\(item.id)"))
                    }
                }
                .padding(Tokens.Spacing.l)
            }
            .listsContentState(context, isEmpty: items.isEmpty)
            .navigationTitle(context.text("Models"))
            .navigationDestination(for: ListSampleItem.self) { item in
                ListsModelDetail(item: item, context: context)
                    .navigationTransition(.zoom(sourceID: item.id, in: zoom))
            }
            .accessibilityIdentifier(context.id("grid"))
        }
    }

    private var columns: [GridItem] {
        if context.variant == "fixed" {
            Array(repeating: GridItem(.flexible(), spacing: Tokens.Spacing.m, alignment: .top), count: context.count("columns"))
        } else {
            [GridItem(.adaptive(minimum: 150), spacing: Tokens.Spacing.m, alignment: .top)]
        }
    }
}

/// A model's tile: its art, name, a second line and its license (D-33).
private struct GridTile: View {
    let item: ListSampleItem
    let context: EntryContext

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            ShelfArt(model: item.model)
                .aspectRatio(1, contentMode: .fit)
                .clipShape(ConcentricRectangle())
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(item.name(context))
                    .font(.headline)
                    .lineLimit(2)
                Text(item.detail(context))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Label(item.model.license, systemImage: "c.circle")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, Tokens.Spacing.xs)
            .padding(.bottom, Tokens.Spacing.xs)
        }
        .padding(Tokens.Spacing.s)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.fill.quaternary, in: .rect(cornerRadius: Tokens.Radius.l))
        .containerShape(.rect(cornerRadius: Tokens.Radius.l))
        .contentShape(.rect(cornerRadius: Tokens.Radius.l))
        .accessibilityElement(children: .combine)
    }
}

/// Stand-in art for a model: its symbol on its own colour.
private struct ShelfArt: View {
    let model: Samples.Model

    var body: some View {
        Rectangle()
            .fill(model.color.gradient)
            .overlay {
                Image(systemName: model.systemImage)
                    .font(.largeTitle)
                    .foregroundStyle(.white)
            }
            .accessibilityHidden(true)
    }
}

// MARK: - Shelves

private struct ShelfStage: View {
    let context: EntryContext
    @State private var position: Int?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let items = ListSamples.items(context.listsRowCount(min(context.itemCount, 20)))
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            HStack(alignment: .firstTextBaseline) {
                Text(context.text("Featured"))
                    .font(.title3.weight(.semibold))
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                if isPaging, !items.isEmpty {
                    Text(context.text("\((position ?? 0) + 1) of \(items.count)"))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                        .accessibilityIdentifier(context.id("page"))
                }
            }
            .padding(.horizontal, Tokens.Spacing.l)
            behaviour(
                ScrollView(.horizontal) {
                    LazyHStack(spacing: isPaging ? 0 : Tokens.Spacing.m) {
                        ForEach(items) { item in
                            card(item)
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollPosition(id: $position)
                .scrollIndicators(.hidden)
            )
            .frame(minHeight: items.isEmpty ? 200 : nil)
            .listsContentState(context, isEmpty: items.isEmpty)
            .accessibilityIdentifier(context.id("shelf"))
        }
    }

    private var isPaging: Bool { context.variant == "paging" }

    @ViewBuilder private func behaviour(_ scroll: some View) -> some View {
        if isPaging {
            scroll.scrollTargetBehavior(.paging)
        } else {
            scroll
                .scrollTargetBehavior(.viewAligned)
                .contentMargins(.horizontal, Tokens.Spacing.l, for: .scrollContent)
        }
    }

    @ViewBuilder private func card(_ item: ListSampleItem) -> some View {
        let base = ShelfCard(item: item, context: context, wide: isPaging)
        if isPaging {
            base
                .padding(.horizontal, Tokens.Spacing.l)
                .containerRelativeFrame(.horizontal)
        } else if context.variant == "transitions" {
            let reduceMotion = reduceMotion
            base
                .containerRelativeFrame(.horizontal, count: 5, span: 2, spacing: Tokens.Spacing.m)
                .scrollTransition { content, phase in
                    content
                        .scaleEffect(phase.isIdentity || reduceMotion ? 1 : 0.88)
                        .opacity(phase.isIdentity ? 1 : 0.55)
                }
        } else {
            base.containerRelativeFrame(.horizontal, count: 5, span: 2, spacing: Tokens.Spacing.m)
        }
    }
}

private struct ShelfCard: View {
    let item: ListSampleItem
    let context: EntryContext
    let wide: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            ShelfArt(model: item.model)
                .aspectRatio(wide ? 16 / 9 : 1, contentMode: .fit)
                .clipShape(.rect(cornerRadius: Tokens.Radius.l))
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(item.name(context))
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text(context.text(item.model.author))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(context.id("card.\(item.id)"))
    }
}
