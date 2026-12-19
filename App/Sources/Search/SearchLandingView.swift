// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import ForgeUI
import SwiftUI
import TipKit

/// Search before anything is typed, as App Store's Search opens: the sign-in card when no site is
/// signed in, Suggested models from Featured, the latest few searches, Browse by Category as
/// tiles, then Sources, Your Library, Printer and Help. Every part works alone (D-36): no printer
/// means no Printer group, no sites means Thingforge's own sources only.
struct SearchLandingView: View {
    let model: DiscoverModel
    let state: SearchBrowseState
    let helpPages: [HelpPage]
    let recents: SearchRecents
    let sourcesRequest: DiscoverSourcesRequest
    let zoom: Namespace.ID
    /// Searches a recent query again.
    let search: (String) -> Void
    let clearRecents: () -> Void
    @Environment(AppRouter.self) private var router
    @Environment(\.workspaceLayout) private var layout
    @Environment(\.dynamicTypeSize) private var typeSize
    private let signInTip = DiscoverSignInTip()
    /// Whether the sign-in card is drawn (TipKit decides; a hidden `TipView` has no height), so
    /// a closed card leaves no gap.
    @State private var showsSignIn = false

    /// How many Featured models Suggested lists.
    static let suggested = 4

    private var columns: DiscoverColumns { DiscoverColumns(layout: layout, typeSize: typeSize) }
    private var groupsAcross: Int { layout == .compact || typeSize.isAccessibilitySize ? 1 : 2 }
    private var tileMinimum: CGFloat { typeSize.isAccessibilitySize ? 300 : 150 }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxl) {
                VStack(alignment: .leading, spacing: 0) {
                    if state.needsSignIn {
                        TipView(signInTip) { _ in
                            signInTip.invalidate(reason: .actionPerformed)
                            sourcesRequest.open()
                        }
                        .onGeometryChange(for: Bool.self) { $0.size.height > 0 } action: { showsSignIn = $0 }
                        .padding(.bottom, showsSignIn ? Tokens.Spacing.xl : 0)
                    }
                    suggested
                }
                recentSearches
                categories
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Tokens.Spacing.xl, alignment: .top), count: groupsAcross),
                          alignment: .leading, spacing: Tokens.Spacing.xxl) {
                    sources
                    library
                    if let printer = state.printer { self.printer(printer) }
                    help
                }
            }
            .padding(.horizontal, columns.margin)
            .padding(.vertical, Tokens.Spacing.l)
        }
        .background(Backdrop.groupedBackground)
        .accessibilityIdentifier("search.landing")
    }

    // MARK: Suggested and recent searches

    @ViewBuilder private var suggested: some View {
        if let featured = model.shelves.featured, !featured.items.isEmpty {
            group(Text("Suggested", tableName: "Search", comment: "Search's landing: models picked from Featured")) {
                ForEach(featured.items.prefix(Self.suggested)) { item in
                    NavigationLink(value: CatalogRoute.item(item)) {
                        MediaRow(Text(verbatim: item.title), subtitle: item.creator.map { Text(verbatim: $0.name) },
                                 chips: [licenseChip(item)]) {
                            CatalogArtwork(item: item, model: model, aspect: 1)
                        }
                        .padding(.vertical, Tokens.Spacing.s)
                    }
                    .buttonStyle(.linkRow)
                    .accessibilityIdentifier("search.suggested.\(item.id.key)")
                }
            }
        }
    }

    private func licenseChip(_ item: CatalogItem) -> RowChip {
        item.license.isPublicDomain
            ? RowChip(id: "license", title: Text("Public Domain", tableName: "Search", comment: "A row's chip: the license"),
                      systemImage: "checkmark.seal")
            : RowChip(id: "license", title: Text(verbatim: item.license.name), systemImage: "c.circle")
    }

    @ViewBuilder private var recentSearches: some View {
        if !recents.isEmpty {
            VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                SectionHeader(Text("Recent Searches", tableName: "Search", comment: "Search's landing: the latest searches")) {
                    HStack(spacing: Tokens.Spacing.l) {
                        Button(action: clearRecents) {
                            Text("Clear", tableName: "Search", comment: "Search's landing: forgets the recent searches")
                        }
                        .accessibilityIdentifier("search.recents.clear")
                        if recents.hasMore {
                            NavigationLink(value: SearchRoute.recentSearches) { SeeAllLabel() }
                                .accessibilityIdentifier("search.recents.see-all")
                        }
                    }
                }
                RowsCard {
                    ForEach(recents.latest, id: \.self) { query in
                        Button {
                            search(query)
                        } label: {
                            LabeledContent {
                                EmptyView()
                            } label: {
                                Label { Text(verbatim: query) } icon: { Image(systemName: "clock.arrow.circlepath") }
                            }
                        }
                        .buttonStyle(.linkRow)
                        .accessibilityHint(Text("Searches for it again", tableName: "Search", comment: "VoiceOver: a recent search's row"))
                    }
                }
            }
        }
    }

    // MARK: Categories

    @ViewBuilder private var categories: some View {
        if !model.categories.isEmpty {
            VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                SectionHeader(Text("Browse by Category", tableName: "Search", comment: "Search's landing: the categories' section"))
                LazyVGrid(columns: [GridItem(.adaptive(minimum: tileMinimum), spacing: Tokens.Spacing.m)], spacing: Tokens.Spacing.m) {
                    ForEach(model.categories) { entry in
                        NavigationLink(value: CatalogRoute.category(entry.category)) {
                            CategoryTileView(category: entry.id, title: Text(verbatim: entry.category.title))
                        }
                        .buttonStyle(.card)
                        .zoomSource(id: CatalogRoute.category(entry.category), in: zoom)
                        .accessibilityIdentifier("search.category.\(entry.id)")
                    }
                }
            }
        }
    }

    // MARK: The groups

    private var sources: some View {
        group(Text("Sources", tableName: "Search", comment: "Search's landing: the catalog's sources")) {
            NavigationLink(value: CatalogRoute.list(title: String(localized: "Featured", table: "Search", comment: "A source: Thingforge's picks"),
                                                    source: .featured, query: CatalogQuery())) {
                IconTileRow(Text("Featured", tableName: "Search", comment: "A source: Thingforge's picks"), systemImage: "star.fill", color: .yellow)
            }
            .buttonStyle(.linkRow)
            NavigationLink(value: CatalogRoute.list(title: String(localized: "Thingforge Originals", table: "Search", comment: "A source: Thingforge's own models"),
                                                    source: .originals, query: CatalogQuery())) {
                // The line goes under the name: `IconTileRow`'s subtitle sits beside it in a card row.
                LabeledContent {
                    EmptyView()
                } label: {
                    Label {
                        VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                            Text("Thingforge Originals", tableName: "Search", comment: "A source: Thingforge's own models")
                            Text("Sized on your device", tableName: "Search", comment: "Thingforge Originals: what's special about them")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    } icon: {
                        IconTile(systemImage: "cube.fill", color: .orange, size: .small)
                    }
                }
            }
            .buttonStyle(.linkRow)
            ForEach(state.sites) { site in
                if site.signedIn {
                    NavigationLink(value: CatalogRoute.list(title: site.name, source: site.id, query: CatalogQuery())) {
                        IconTileRow(Text(verbatim: site.name), value: Text("Signed In", tableName: "Search", comment: "A site's row: the person is signed in"),
                                    systemImage: "link", color: .blue)
                    }
                    .buttonStyle(.linkRow)
                    .accessibilityIdentifier("search.source.\(site.id.rawValue)")
                } else {
                    // The card row puts the button under the name at the accessibility sizes.
                    LabeledContent {
                        Button {
                            sourcesRequest.open()
                        } label: {
                            Text("Sign In", tableName: "Search", comment: "A site's row: opens the sources to sign in")
                        }
                        .actionButton(.secondary)
                        .accessibilityLabel(Text("Sign in to \(site.name)", tableName: "Search", comment: "VoiceOver: a site's Sign In; the site's name"))
                    } label: {
                        Label { Text(verbatim: site.name) } icon: { IconTile(systemImage: "link", color: .blue, size: .small) }
                    }
                    .accessibilityIdentifier("search.source.\(site.id.rawValue)")
                }
            }
        }
    }

    private var library: some View {
        group(Text("Your Library", tableName: "Search", comment: "Search's landing: what Library holds")) {
            libraryRow(Text("Models", tableName: "Search", comment: "Your Library: models"), systemImage: "cube",
                       count: state.library?.models, filter: .models)
            libraryRow(Text("G-code", tableName: "Search", comment: "Your Library: sliced G-code files"), systemImage: "printer.filled.and.paper",
                       count: state.library?.prints, filter: .prints)
            libraryRow(Text("Scans", tableName: "Search", comment: "Your Library: scans made in Create"), systemImage: "camera.viewfinder",
                       count: state.library?.captures, filter: .captures)
            libraryRow(Text("Folders", tableName: "Search", comment: "Your Library: the folders it reads"), systemImage: "folder",
                       count: state.library?.folders, filter: .all)
        }
    }

    private func libraryRow(_ title: Text, systemImage: String, count: Int?, filter: LibraryFilter) -> some View {
        Button {
            router.showLibrary(filter)
        } label: {
            LabeledContent {
                if let count { Text(count, format: .number) }
            } label: {
                Label { title } icon: { Image(systemName: systemImage) }
            }
        }
        .buttonStyle(.linkRow)
    }

    private func printer(_ printer: SearchBrowseState.Printer) -> some View {
        group(Text("Printer", tableName: "Search", comment: "Search's landing: the selected printer's lists")) {
            if printer.offers(.fileUploading) {
                NavigationLink(value: SearchRoute.printerFiles(matching: nil)) {
                    LabeledContent {
                        EmptyView()
                    } label: {
                        Label {
                            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                                Text("Files", tableName: "Search", comment: "Printer: the files on the printer")
                                Text("On \(printer.name)", tableName: "Search", comment: "Printer: whose files; the printer's name")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: "doc.text")
                        }
                    }
                }
                .buttonStyle(.linkRow)
            }
            if printer.offers(.macroRunning) {
                linkRow(Text("Macros", tableName: "Search", comment: "Printer: the printer's macros"), systemImage: "number", route: .printerMacros)
            }
            if printer.offers(.jobHistory) {
                linkRow(Text("History", tableName: "Search", comment: "Printer: the printer's past jobs"), systemImage: "clock", route: .printerHistory)
            }
        }
    }

    @ViewBuilder private var help: some View {
        if !helpPages.isEmpty {
            group(Text("Help", tableName: "Search", comment: "Search's landing: the help pages")) {
                ForEach(helpPages) { page in
                    linkRow(Text(verbatim: page.title), systemImage: "book", route: .help(page.topic))
                }
            }
        }
    }

    private func linkRow(_ title: Text, systemImage: String, route: SearchRoute) -> some View {
        NavigationLink(value: route) {
            LabeledContent {
                EmptyView()
            } label: {
                Label { title } icon: { Image(systemName: systemImage) }
            }
        }
        .buttonStyle(.linkRow)
    }

    /// A titled group of a few rows in a card (UI-51's exception for a few rows on a page that
    /// isn't a list, so the groups can sit side by side).
    private func group(_ title: Text, @ViewBuilder rows: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            SectionHeader(title)
            RowsCard(rows: rows)
        }
    }
}
