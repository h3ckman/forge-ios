// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

// Shelves and section headers (starter pattern 9): a page of shelves, as Discover and Library's
// home use, whose cards zoom into their pages.

extension CollectionPatternEntries {
    static let shelves = GalleryEntry(
        id: "kit.shelves-and-headers", name: "Shelves and Headers",
        summary: "A page of sections, each a header with a count and See All over a shelf of cards that zoom into their pages.",
        group: .collectionsAndCards, layer: .pattern, status: .needsReview,
        variants: [Variant("discover", "Discover Home", note: "Tap a card to zoom into its page; See All opens the whole section."),
                   Variant("headers", "Header Styles"),
                   Variant("paging", "One at a Time"),
                   Variant("rows", "Shelves of Rows"),
                   Variant("page", "A Card's Page", note: "Opened on a story's page; Back shrinks it into its card.")],
        states: [.full, .empty, .loading, .error],
        controls: [.textLength, .toggle("peek", "Peek at the next card", true),
                   .choice("paging", "New this week pages", ["Free", "One at a Time"])],
        rules: [3, 9, 22, 35, 38, 39, 43, 44, 47],
        builtFrom: ["ShelfSection", "Shelf(_:columns:rows:peeks:paging:)", "SectionHeader", "SectionTitleLink", "SeeAllLabel",
                    "CardLink", ".buttonStyle(.card)", ".cardSize(_:)", ".zoomSource(id:in:)", ".zoomTransition(from:in:)", ".scrollTargetBehavior(.viewAligned(limitBehavior:))",
                    ".containerRelativeFrame(_:count:span:spacing:)", ".scrollTransition", "NavigationStack(path:)"],
        usedIn: ["Discover", "Library (home)", "Create (templates)"],
        whenToUse: "A page that samples several collections: a few of each in a shelf, with See All to the rest. A featured shelf of big cards moves one at a time; a shelf of rows packs a ranked list; a subtitle says why a section is there.",
        whenNotToUse: "The whole of one collection, or things people compare: use the collection browser's grid or a list. No more than about twenty cards in a shelf, and never a shelf inside a shelf.",
        motion: "Cards ease smaller and fainter as they scroll off, and settle on a card's edge. A card zooms into its page and shrinks back into its place on Back. With Reduce Motion the cards only fade as they leave, and pages cross-fade.",
        snippet: """
        ShelfSection(Text("New this week"), count: models.count, models, peeks: true,
                     seeAll: { path.append(.newThisWeek) }) { model in
            CardLink(value: model, zoomIn: zoom) { ModelCard(…) }
        }
        """,
        stage: .screen, branchesAtRegularWidth: true,
        added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        ShelvesStage(context: context)
    }
}

private enum ShelfRoute: Hashable {
    case model(String)
    case story(String)
    case section(String)
}

private struct ShelvesStage: View {
    let context: EntryContext
    @State private var path: [ShelfRoute]
    @State private var retried = false
    @Namespace private var zoom
    @Environment(\.horizontalSizeClass) private var sizeClass

    init(context: EntryContext) {
        self.context = context
        _path = State(initialValue: context.variant == "page" ? [.story(Samples.editorialStories[0].id)] : [])
    }

    private var isLoading: Bool { context.state == .loading }
    private var wide: Bool { sizeClass == .regular }
    private var models: [Samples.Model] { context.state == .empty ? [] : context.models }

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if context.state == .error && !retried {
                    ContentUnavailableView {
                        Label(context.text("Couldn't Load Discover"), systemImage: "wifi.exclamationmark")
                    } description: {
                        Text(context.text("Check your connection, then try again."))
                    } actions: {
                        Button(context.text("Retry"), systemImage: "arrow.clockwise") { retried = true }.actionButton(.primary)
                    }
                } else if models.isEmpty {
                    ContentUnavailableView {
                        Label(context.text("Nothing to Discover Yet"), systemImage: "safari")
                    } description: {
                        Text(context.text("Add a catalog site to see new and popular models here."))
                    } actions: {
                        Button(context.text("Add a Catalog"), systemImage: "plus") {}.buttonStyle(.borderedProminent)
                    }
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: Tokens.Spacing.xxl) { sections }
                            .padding(.vertical, Tokens.Spacing.l)
                    }
                    .accessibilityIdentifier(context.id("page"))
                }
            }
            .background(Backdrop.groupedBackground)
            .navigationTitle(context.text(context.variant == "headers" ? "Headers" : "Discover"))
            .navigationDestination(for: ShelfRoute.self) { route in
                destination(route).zoomTransition(from: route, in: zoom)
            }
        }
    }

    @ViewBuilder private var sections: some View {
        switch context.variant {
        case "headers": HeaderStyles(context: context, models: models)
        case "paging":
            stories
            newThisWeek(paging: .byOne)
        case "rows":
            mostPrinted
            quickPrints(rows: 2)
        default:
            stories
            newThisWeek(paging: context.choice("paging") == "One at a Time" ? .byOne : .free)
            fitsYourPrinter
            mostPrinted
            timelapses
        }
    }

    private var peeks: Bool { context.flag("peek") }

    private var stories: some View {
        ShelfSection(Text(context.text("Featured")), Samples.editorialStories, columns: wide ? 2 : 1, peeks: peeks,
                     paging: .byOne) { story in
            CardLink(value: ShelfRoute.story(story.id), zoomIn: zoom) {
                SampleCards.editorial(story, context, size: .fullBleed)
            }
            .cardState(isLoading ? .loading : .normal)
        }
        .accessibilityIdentifier(context.id("featured"))
    }

    private func newThisWeek(paging: ShelfPaging) -> some View {
        ShelfSection(Text(context.text("New this week", long: "New this week from every catalog you follow")), count: models.count,
                     models, columns: wide ? 4 : 2, peeks: peeks, paging: paging,
                     seeAll: { path.append(.section("new")) }) { model in
            CardLink(value: ShelfRoute.model(model.id), zoomIn: zoom) {
                SampleCards.model(model, context)
            }
            .cardState(isLoading ? .loading : .normal)
        }
        .accessibilityIdentifier(context.id("new"))
    }

    private var fitsYourPrinter: some View {
        let fitting = models.filter { Samples.fit($0) == .fits }
        return ShelfSection(Text(context.text("Fits your printer")),
                            subtitle: Text(context.text("Picked for the \(Samples.fitPrinter)'s bed")),
                            count: fitting.count, fitting, columns: wide ? 6 : 3, peeks: peeks, headerStyle: .titleLink,
                            seeAll: { path.append(.section("fits")) }) { model in
            CardLink(value: ShelfRoute.model(model.id), zoomIn: zoom) {
                SampleCards.model(model, context, size: .compact)
            }
            .cardState(isLoading ? .loading : .normal)
        }
    }

    private var mostPrinted: some View {
        ShelfSection(Text(context.text("Most printed")), count: models.count, Array(models.enumerated().map(RankedModel.init)),
                     columns: wide ? 2 : 1, rows: 3, peeks: peeks, seeAll: { path.append(.section("popular")) }) { ranked in
            NavigationLink(value: ShelfRoute.model(ranked.model.id)) {
                RankedRow(ranked: ranked, context: context)
                    .printingPlaceholder(isLoading: isLoading)
            }
            .buttonStyle(.plain)
            .zoomSource(id: ShelfRoute.model(ranked.model.id), in: zoom)
        }
        .accessibilityIdentifier(context.id("most-printed"))
    }

    private func quickPrints(rows: Int) -> some View {
        ShelfSection(Text(context.text("Quick prints")), subtitle: Text(context.text("Under an hour")),
                     models, columns: wide ? 5 : 3, rows: rows, peeks: peeks) { model in
            CardLink(value: ShelfRoute.model(model.id), zoomIn: zoom) {
                SampleCards.model(model, context, size: .compact)
            }
            .cardState(isLoading ? .loading : .normal)
        }
    }

    private var timelapses: some View {
        ShelfSection(Text(context.text("From the community")), subtitle: Text(context.text("Timelapses of these models printing")),
                     Array(models.prefix(6)), columns: wide ? 3 : 1, peeks: true) { model in
            SampleCards.opening(SampleCards.media(model, context))
                .cardState(isLoading ? .loading : .normal)
        }
    }

    @ViewBuilder private func destination(_ route: ShelfRoute) -> some View {
        switch route {
        case .model(let id):
            CollectionModelPage(model: models.first { $0.id == id } ?? Samples.models[0], context: context)
        case .story(let id):
            StoryPage(story: Samples.editorialStories.first { $0.id == id } ?? Samples.editorialStories[0], context: context,
                      models: models, zoom: zoom)
        case .section(let id):
            SectionPage(title: sectionTitle(id), models: id == "fits" ? models.filter { Samples.fit($0) == .fits } : models,
                        context: context, zoom: zoom)
        }
    }

    private func sectionTitle(_ id: String) -> String {
        switch id {
        case "fits": context.text("Fits your printer")
        case "popular": context.text("Most printed")
        default: context.text("New this week")
        }
    }
}

// MARK: - Header styles

private struct HeaderStyles: View {
    let context: EntryContext
    let models: [Samples.Model]
    @State private var sort = "Newest"

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xxl) {
            styled(context.text("Count and See All")) {
                SectionHeader(Text(context.text("Recent prints", long: "Recently finished prints on every printer")), count: 31) {
                    Button {} label: { SeeAllLabel() }
                }
            }
            styled(context.text("With a subtitle")) {
                SectionHeader(Text(context.text("For your Ender 3 Pro")),
                              subtitle: Text(context.text("Fits a 220 mm bed, in PLA or PETG")), count: 12) {
                    Button {} label: { SeeAllLabel() }
                }
            }
            styled(context.text("The title opens it")) {
                SectionTitleLink(Text(context.text("Gridfinity", long: "Gridfinity bins, baseplates and lids")), count: 48) {}
            }
            styled(context.text("With a menu")) {
                SectionHeader(Text(context.text("Queue")), count: 4) {
                    Menu {
                        Picker(context.text("Sort"), selection: $sort) {
                            Text(context.text("Newest")).tag("Newest")
                            Text(context.text("Shortest")).tag("Shortest")
                            Text(context.text("Printer")).tag("Printer")
                        }
                    } label: {
                        Label(context.text("Sort"), systemImage: "arrow.up.arrow.down")
                            .labelStyle(.iconOnly)
                            .frame(minWidth: Tokens.Size.hitTarget, minHeight: Tokens.Size.hitTarget)
                    }
                }
            }
            styled(context.text("Title only")) {
                SectionHeader(Text(context.text("Materials")))
            }
        }
    }

    private func styled(_ caption: String, @ViewBuilder header: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            Text(caption).font(.caption.weight(.semibold)).foregroundStyle(.secondary).textCase(.uppercase)
                .padding(.horizontal, Tokens.Spacing.l)
            header().padding(.horizontal, Tokens.Spacing.l)
            Shelf(models, columns: 3, peeks: true) { model in
                SampleCards.opening(SampleCards.model(model, context, size: .compact))
            }
            .contentMargins(.horizontal, Tokens.Spacing.l, for: .scrollContent)
        }
    }
}

// MARK: - Ranked rows

private struct RankedModel: Identifiable {
    let rank: Int
    let model: Samples.Model
    var id: String { model.id }

    init(_ pair: (offset: Int, element: Samples.Model)) {
        rank = pair.offset + 1
        model = pair.element
    }
}

/// A ranked row in a shelf of rows: the rank, a thumbnail and two lines, as in a top chart.
private struct RankedRow: View {
    let ranked: RankedModel
    let context: EntryContext

    var body: some View {
        HStack(spacing: Tokens.Spacing.m) {
            Text(ranked.rank, format: .number)
                .textRole(.number)
                .font(.title3.weight(.semibold))
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .frame(minWidth: Tokens.Spacing.xl)
            CollectionArt.ModelThumbnail(model: ranked.model)
                .frame(width: Tokens.Size.thumbnail * 1.3, height: Tokens.Size.thumbnail * 1.3)
                .clipShape(.rect(cornerRadius: Tokens.Radius.m))
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(context.text(ranked.model.name)).textRole(.header).font(.headline).lineLimit(1)
                Text(context.text("\(ranked.model.author) · \(context.number(Double(1_400 - ranked.rank * 137))) prints"))
                    .textRole(.body).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, Tokens.Spacing.xs)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Pages

/// A story's page: its art, headline and words, and a shelf of the models it mentions.
private struct StoryPage: View {
    let story: Samples.EditorialStory
    let context: EntryContext
    let models: [Samples.Model]
    let zoom: Namespace.ID

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
                CollectionArt.StoryArt(story: story)
                    .aspectRatio(4 / 3, contentMode: .fit)
                    .clipShape(.rect(cornerRadius: Tokens.Radius.xl))
                    .padding(.horizontal, Tokens.Spacing.l)
                VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                    Text(context.text(story.eyebrow)).font(.caption.weight(.semibold)).textCase(.uppercase).foregroundStyle(.secondary)
                    Text(context.text(story.headline)).textRole(.title).font(.title.bold())
                    Text(context.text(story.summary)).font(.title3).foregroundStyle(.secondary)
                    Text(context.text("A made-up story in the Gallery's sample data. It stands in for a Discover article: a few paragraphs, the models it talks about, and a way back to the shelf it came from."))
                        .font(.body)
                        .padding(.top, Tokens.Spacing.s)
                }
                .padding(.horizontal, Tokens.Spacing.l)
                ShelfSection(Text(context.text("In this story")), count: min(models.count, 4), Array(models.prefix(4)),
                             columns: 2, peeks: true) { model in
                    CardLink(value: ShelfRoute.model(model.id), zoomIn: zoom) { SampleCards.model(model, context) }
                }
            }
            .padding(.vertical, Tokens.Spacing.l)
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
        }
        .background(Backdrop.groupedBackground)
        .navigationTitle(context.text(story.eyebrow))
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }
}

/// See All: the whole section as a grid of cards.
private struct SectionPage: View {
    let title: String
    let models: [Samples.Model]
    let context: EntryContext
    let zoom: Namespace.ID
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: CardSize.regular.minimumWidth(for: dynamicTypeSize)), spacing: Tokens.Spacing.m, alignment: .top)],
                      spacing: Tokens.Spacing.m) {
                ForEach(models) { model in
                    CardLink(value: ShelfRoute.model(model.id), zoomIn: zoom) { SampleCards.model(model, context) }
                }
            }
            .padding(Tokens.Spacing.l)
        }
        .background(Backdrop.groupedBackground)
        .navigationTitle(title)
        .navigationSubtitle(Text(context.text("\(models.count) models")))
    }
}
