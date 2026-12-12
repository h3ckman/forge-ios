// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import ForgeUI
import SwiftUI

/// Discover's home (forge D-33, `docs/discover.md`): the first thing people see. A story card,
/// then rows (Featured, Simple shapes, Recent projects, Saved, later each connected site), each
/// with See all, then categories across sources. Works with no printer and no projects (D-36);
/// with a printer, every card says whether it fits.
struct DiscoverView: View {
    var model: DiscoverModel = .shared
    @Environment(\.workspaceLayout) private var layout
    @State private var router = AppRouter.shared

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Tokens.Spacing.xl) {
                switch model.home {
                case .loading:
                    ProgressView().frame(maxWidth: .infinity, minHeight: 240)
                case .loaded(let home):
                    if !home.stories.isEmpty { stories(home.stories) }
                    if let featured = home.sections.first(where: { $0.source == .featured }) { row(featured) }
                    if let shapes = home.sections.first(where: { $0.source == .originals }) {
                        row(shapes, title: String(localized: "Simple shapes"),
                            subtitle: String(localized: "Thingforge Originals: sized on your device, no download"))
                    }
                    recentRow
                    savedRow
                    ForEach(home.sections.filter { $0.source == .featured }.dropFirst()) { row($0) }
                    ForEach(home.sections.filter { ![.featured, .originals, .saved].contains($0.source) }) { row($0) }
                    categoriesGrid
                    fromTheWeb
                    footer
                }
            }
            .padding(.vertical, Tokens.Spacing.l)
        }
        .safeAreaInset(edge: .top) {
            GuideTipView("tour.start").padding(.horizontal, Tokens.Spacing.l)
        }
        .catalogDestinations(model)
        .task { await model.load() }
        .refreshable { await model.load() }
        .onReceive(NotificationCenter.default.publisher(for: SharedImports.didFile)) { _ in
            Task { await model.refreshPersonal() }
        }
    }

    private var compact: Bool { layout == .compact }
    private var cardWidth: CGFloat { compact ? 168 : 208 }
    private var margin: CGFloat { compact ? Tokens.Spacing.l : Tokens.Spacing.xl }

    // MARK: Stories

    private func stories(_ stories: [CatalogStory]) -> some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: Tokens.Spacing.m) {
                ForEach(stories) { story in
                    NavigationLink(value: CatalogRoute.item(story.item)) { StoryCard(story: story, model: model) }
                        .buttonStyle(.plain)
                        .containerRelativeFrame(.horizontal, count: compact ? 1 : (layout == .medium ? 2 : 3), spacing: Tokens.Spacing.m)
                }
            }
            .scrollTargetLayout()
        }
        .safeAreaPadding(.horizontal, margin)
        .scrollTargetBehavior(.viewAligned)
        .scrollIndicators(.hidden)
    }

    // MARK: Rows

    private func header(_ title: String, subtitle: String?, seeAll: CatalogRoute?) -> some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                Text(title).font(.title2.bold())
                if let subtitle { Text(subtitle).font(.subheadline).foregroundStyle(.secondary) }
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            Spacer()
            if let seeAll {
                NavigationLink("See All", value: seeAll)
            }
        }
        .padding(.horizontal, margin)
    }

    private func cards(_ items: [CatalogItem]) -> some View {
        ScrollView(.horizontal) {
            LazyHStack(alignment: .top, spacing: Tokens.Spacing.l) {
                ForEach(items) { item in
                    NavigationLink(value: CatalogRoute.item(item)) { CatalogCard(item: item, model: model, width: cardWidth) }
                        .buttonStyle(.plain)
                }
            }
            .scrollTargetLayout()
        }
        .safeAreaPadding(.horizontal, margin)
        .scrollTargetBehavior(.viewAligned)
        .scrollIndicators(.hidden)
    }

    private func row(_ section: CatalogSection, title: String? = nil, subtitle: String? = nil) -> some View {
        let title = title ?? section.title
        return VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            header(title, subtitle: subtitle ?? section.subtitle,
                   seeAll: section.seeAll.map { .list(title: title, source: section.source, query: $0) })
            cards(section.items)
        }
    }

    @ViewBuilder private var recentRow: some View {
        if !model.recentProjects.isEmpty {
            VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Recent projects").font(.title2.bold()).accessibilityAddTraits(.isHeader)
                    Spacer()
                    Button("Projects") { router.tab = .projects }
                }
                .padding(.horizontal, margin)
                ScrollView(.horizontal) {
                    LazyHStack(alignment: .top, spacing: Tokens.Spacing.l) {
                        ForEach(model.recentProjects) { item in
                            Button {
                                router.project = item.pageURL
                                router.tab = .projects
                            } label: { CatalogCard(item: item, model: model, width: cardWidth * 0.8) }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .safeAreaPadding(.horizontal, margin)
                .scrollIndicators(.hidden)
            }
        }
    }

    @ViewBuilder private var savedRow: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            header(String(localized: "Saved"), subtitle: nil,
                   seeAll: model.savedItems.isEmpty ? nil : .list(title: String(localized: "Saved"), source: .saved, query: CatalogQuery()))
            if model.savedItems.isEmpty {
                Label {
                    Text("Tap \(Image(systemName: "bookmark")) on any model to keep it here. Saved models stay on this device.")
                } icon: {
                    Image(systemName: "bookmark").foregroundStyle(.tint)
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .padding(.horizontal, margin)
            } else {
                cards(model.savedItems)
            }
        }
    }

    // MARK: Categories and the rest

    @ViewBuilder private var categoriesGrid: some View {
        if !model.categories.isEmpty {
            VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
                header(String(localized: "Browse by category"), subtitle: nil, seeAll: nil)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Tokens.Spacing.xl, alignment: .top), count: compact ? 1 : 2),
                          spacing: 0) {
                    ForEach(model.categories) { entry in
                        NavigationLink(value: CatalogRoute.category(entry.category)) {
                            VStack(spacing: 0) {
                                HStack {
                                    Label {
                                        Text(entry.category.title).foregroundStyle(.primary)
                                    } icon: {
                                        Image(systemName: CategoryStyle.symbol(entry.id)).foregroundStyle(.tint)
                                            .frame(width: 32)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.forward").font(.footnote.bold()).foregroundStyle(.tertiary)
                                }
                                .padding(.vertical, Tokens.Spacing.m)
                                Divider()
                            }
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, margin)
            }
        }
    }

    private var fromTheWeb: some View {
        GroupBox {
            Text("Found a model on Printables, MakerWorld or another site? Share its page from Safari to Thingforge: it lands in Projects with its source, creator and licence.")
                .font(.subheadline)
                .frame(maxWidth: .infinity, alignment: .leading)
        } label: {
            Label("From other sites", systemImage: "square.and.arrow.up")
        }
        .padding(.horizontal, margin)
    }

    @ViewBuilder private var footer: some View {
        if let updated = model.featuredUpdated {
            Text("Featured list updated \(updated.formatted(Date.FormatStyle(date: .long, time: .omitted, timeZone: .gmt))). Pictures and downloads come straight from each model's source.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.horizontal, margin)
        }
    }
}

/// The story card at the top: a picture, a kicker, a headline, a line of text.
struct StoryCard: View {
    let story: CatalogStory
    let model: DiscoverModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            CatalogArtwork(item: story.item, model: model, aspect: 16 / 10)
            VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                if let kicker = story.kicker {
                    Text(kicker.uppercased()).font(.caption.bold()).foregroundStyle(.secondary)
                }
                Text(story.title).font(.title3.bold()).foregroundStyle(.primary)
                Text(story.body).font(.subheadline).foregroundStyle(.secondary).lineLimit(3, reservesSpace: true)
            }
            .padding(Tokens.Spacing.l)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(.background.secondary)
        .clipShape(.rect(cornerRadius: Tokens.Radius.l))
        .accessibilityElement(children: .combine)
    }
}

#Preview("Discover") {
    let model = DiscoverModel(savedFile: nil, projects: { [] })
    model.loadsImages = false
    return NavigationStack { DiscoverView(model: model).navigationTitle("Discover") }
}
