// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// Where a Discover card leads: a model's page, from the shelf it was in (so each card is its
/// own zoom source), or a shelf's See All.
enum DiscoverRoute: Hashable {
    case model(String, from: String)
    case section(DiscoverShelf)
}

enum DiscoverShelf: String, Hashable {
    case new, fits, top

    var title: String {
        switch self {
        case .new: "New This Week"
        case .fits: "Fits Your Ender 3 Pro"
        case .top: "Top This Week"
        }
    }
}

/// The Discover tab: a hero carousel of stories, shelves with See All, the week's top prints as
/// ranked rows, and editorial cards, every card zooming into its model's page.
struct DiscoverPage: View {
    let context: EntryContext
    @State private var path: [DiscoverRoute]
    @Namespace private var zoom
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize

    init(context: EntryContext, openModel: String? = nil) {
        self.context = context
        _path = State(initialValue: openModel.map { [.model($0, from: "open")] } ?? [])
    }

    private var wide: Bool { sizeClass == .regular && !typeSize.isAccessibilitySize }
    /// Model shelves show one card at a time at the accessibility sizes, so a card's title has
    /// the width to wrap rather than cut (UI-44).
    private var modelColumns: Int { wide ? 4 : typeSize.isAccessibilitySize ? 1 : 2 }
    /// At the accessibility sizes the title itself opens the shelf, its chevron after it, so the
    /// header stacks rather than squeezing See All beside the title (UI-44).
    private var shelfHeader: ShelfHeaderStyle { typeSize.isAccessibilitySize ? .titleLink : .seeAll }
    private var models: [Samples.Model] { context.models }

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if context.isOffline {
                    ContentUnavailableView {
                        Label(context.text("You're Offline"), systemImage: "wifi.slash")
                    } description: {
                        Text(context.text("Discover needs the internet. Library and your printers on this network still work."))
                    } actions: {
                        Button(context.text("Try Again"), systemImage: "arrow.clockwise") {}.actionButton(.primary)
                    }
                } else if models.isEmpty {
                    ContentUnavailableView {
                        Label(context.text("Nothing to Discover Yet"), systemImage: "safari")
                    } description: {
                        Text(context.text("Follow a catalog site in Settings and its models show up here."))
                    }
                } else {
                    shelves
                }
            }
            .navigationTitle(context.text("Discover"))
            .settingsButton(context)
            .navigationDestination(for: DiscoverRoute.self) { route in
                switch route {
                case .model(let id, _):
                    SceneModelPage(model: Samples.model(named: id), context: context)
                        .zoomTransition(from: route, in: zoom)
                case .section(let shelf):
                    sectionPage(shelf)
                }
            }
        }
    }

    private var shelves: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxl) {
                Shelf(Samples.editorialStories, columns: wide ? 2 : 1, peeks: true, paging: .byOne) { story in
                    CardLink(value: DiscoverRoute.model(Samples.model(for: story).id, from: "hero.\(story.id)"), zoomIn: zoom) {
                        SampleCards.editorial(story, context, size: .fullBleed)
                    }
                    .accessibilityIdentifier(context.id("hero.\(story.id)"))
                }
                .contentMargins(.horizontal, Tokens.Spacing.l, for: .scrollContent)
                ShelfSection(Text(context.text(DiscoverShelf.new.title)), count: models.count, models, columns: modelColumns,
                             peeks: true, headerStyle: shelfHeader, seeAll: { path.append(.section(.new)) }) { model in
                    modelCard(model, shelf: .new)
                }
                topRows
                ShelfSection(Text(context.text(DiscoverShelf.fits.title)), subtitle: Text(context.text("Checked against its 220 mm bed")),
                             count: fitting.count, fitting, columns: modelColumns, peeks: true,
                             headerStyle: shelfHeader, seeAll: { path.append(.section(.fits)) }) { model in
                    modelCard(model, shelf: .fits)
                }
                ShelfSection(Text(context.text("Stories")), Samples.editorialStories.reversed(), columns: wide ? 3 : 1, peeks: true) { story in
                    CardLink(value: DiscoverRoute.model(Samples.model(for: story).id, from: "story.\(story.id)"), zoomIn: zoom) {
                        SampleCards.editorial(story, context, size: .large)
                    }
                }
            }
            .padding(.vertical, Tokens.Spacing.l)
        }
        .background(Backdrop.groupedBackground)
    }

    private var fitting: [Samples.Model] { models.filter { Samples.fit($0) == .fits } }

    private var ranked: [RankedModel] {
        models.sorted { $0.minutes < $1.minutes }.enumerated().map { RankedModel(rank: $0.offset + 1, model: $0.element) }
    }

    private var topRows: some View {
        ShelfSection(Text(context.text(DiscoverShelf.top.title)), subtitle: Text(context.text("Printed most by people near you")),
                     count: ranked.count, ranked, columns: wide ? 2 : 1, rows: 3, peeks: true, headerStyle: .titleLink,
                     seeAll: { path.append(.section(.top)) }) { entry in
            NavigationLink(value: DiscoverRoute.model(entry.model.id, from: "top")) {
                rankedRow(entry)
            }
            .buttonStyle(.plain)
            .zoomSource(id: DiscoverRoute.model(entry.model.id, from: "top"), in: zoom)
        }
    }

    private func rankedRow(_ entry: RankedModel) -> some View {
        RankedRow(rank: entry.rank, Text(context.text(entry.model.name)),
                  subtitle: Text(context.text("\(entry.model.author) · \(entry.model.material)"))) {
            CollectionArt.ModelThumbnail(model: entry.model)
        }
        .padding(.vertical, Tokens.Spacing.xs)
        .contentShape(.rect)
    }

    private func modelCard(_ model: Samples.Model, shelf: DiscoverShelf) -> some View {
        CardLink(value: DiscoverRoute.model(model.id, from: shelf.rawValue), zoomIn: zoom) {
            SampleCards.model(model, context)
        }
        .accessibilityIdentifier(context.id("\(shelf.rawValue).\(model.id)"))
    }

    private func sectionPage(_ shelf: DiscoverShelf) -> some View {
        Group {
            if shelf == .top {
                List(ranked) { entry in
                    NavigationLink(value: DiscoverRoute.model(entry.model.id, from: "all.top")) { rankedRow(entry) }
                        .zoomSource(id: DiscoverRoute.model(entry.model.id, from: "all.top"), in: zoom)
                }
                .listStyle(.plain)
            } else {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: CardSize.regular.minimumWidth * (typeSize.isAccessibilitySize ? 2 : 1)),
                                                 spacing: Tokens.Spacing.m, alignment: .top)],
                              spacing: Tokens.Spacing.m) {
                        ForEach(shelf == .fits ? fitting : models) { model in
                            CardLink(value: DiscoverRoute.model(model.id, from: "all.\(shelf.rawValue)"), zoomIn: zoom) {
                                SampleCards.model(model, context)
                            }
                        }
                    }
                    .padding(Tokens.Spacing.l)
                }
                .background(Backdrop.groupedBackground)
            }
        }
        .navigationTitle(context.text(shelf.title))
    }
}

/// A model in the week's ranking.
private struct RankedModel: Identifiable {
    let rank: Int
    let model: Samples.Model
    var id: String { model.id }
}
