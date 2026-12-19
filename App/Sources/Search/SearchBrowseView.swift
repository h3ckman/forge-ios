// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import ForgeUI
import SwiftUI
import TipKit

/// Search before anything is typed (forge D-33 update; round 3, 3.1 and 3.5): the sign-in card
/// when no site is signed in, categories as tiles, then Sources, Your library, Printer and Help.
/// One column of sections on iPhone with two columns of tiles; wider windows put three tiles in
/// a row and the sections side by side. Every part works alone (D-36): no printer means no
/// Printer section, no sites means Thingforge's own sources only.
struct SearchBrowseView: View {
    let model: DiscoverModel
    let state: SearchBrowseState
    let helpPages: [HelpPage]
    @Environment(\.workspaceLayout) private var layout
    @Environment(AppRouter.self) private var router
    var sourcesRequest: DiscoverSourcesRequest = .shared
    private let signInTip = DiscoverSignInTip()
    /// Whether the sign-in card is drawn (TipKit decides; a hidden `TipView` has no height).
    /// The space under it follows, so a closed card leaves no gap.
    @State private var showsSignIn = false
    @AppStorage(OverhaulSwitch.rebuilt.rawValue) private var rebuilt = false

    private var compact: Bool { layout == .compact }
    private var margin: CGFloat { compact ? Tokens.Spacing.l : Tokens.Spacing.xl }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xl) {
                VStack(alignment: .leading, spacing: 0) {
                    if state.needsSignIn {
                        TipView(signInTip) { _ in
                            signInTip.invalidate(reason: .actionPerformed)
                            sourcesRequest.open()
                        }
                        .onGeometryChange(for: Bool.self) { $0.size.height > 0 } action: { showsSignIn = $0 }
                        .padding(.bottom, showsSignIn ? Tokens.Spacing.xl : 0)
                    }
                    categories
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Tokens.Spacing.xl, alignment: .top), count: compact ? 1 : 2),
                          alignment: .leading, spacing: Tokens.Spacing.xl) {
                    sources
                    library
                    if let printer = state.printer { self.printer(printer) }
                    help
                }
            }
            .padding(.horizontal, margin)
            .padding(.vertical, Tokens.Spacing.l)
        }
        .background(Color(.systemGroupedBackground))
    }

    // MARK: Categories

    @ViewBuilder private var categories: some View {
        if !model.categories.isEmpty {
            VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
                BrowseHeader("Browse by category")
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Tokens.Spacing.m), count: compact ? 2 : 3),
                          spacing: Tokens.Spacing.m) {
                    ForEach(model.categories) { entry in
                        NavigationLink(value: CatalogRoute.category(entry.category)) { CategoryTile(category: entry.category) }
                            .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    // MARK: Sources

    private var sources: some View {
        BrowseGroup("Sources") {
            NavigationLink(value: CatalogRoute.list(title: String(localized: "Featured"), source: .featured, query: CatalogQuery())) {
                BrowseRow("Featured", symbol: "star")
            }
            NavigationLink(value: CatalogRoute.list(title: String(localized: "Thingforge Originals"), source: .originals, query: CatalogQuery())) {
                BrowseRow("Thingforge Originals", symbol: "cube", subtitle: String(localized: "Sized on your device"))
            }
            ForEach(state.sites) { site in
                if site.signedIn {
                    NavigationLink(value: CatalogRoute.list(title: site.name, source: site.id, query: CatalogQuery())) {
                        BrowseRow(Text(verbatim: site.name), symbol: "link") { Text("Signed in").foregroundStyle(.secondary) }
                    }
                } else {
                    BrowseRow(Text(verbatim: site.name), symbol: "link", chevron: false) {
                        Button("Sign In") { sourcesRequest.open() }
                            .actionButton(.secondary)
                            .accessibilityLabel(Text("Sign in to \(site.name)"))
                    }
                }
            }
        }
    }

    // MARK: Your library

    private var library: some View {
        BrowseGroup("Your library") {
            libraryRow("Models", symbol: "cube", count: state.library?.models, filter: .models)
            libraryRow("Prints", symbol: "square.stack.3d.up", count: state.library?.prints, filter: .prints)
            libraryRow("Captures", symbol: "camera", count: state.library?.captures, filter: .captures)
            libraryRow("Folders", symbol: "folder", count: state.library?.folders, filter: .all)
        }
    }

    private func libraryRow(_ title: LocalizedStringKey, symbol: String, count: Int?, filter: LibraryFilter) -> some View {
        Button { router.showLibrary(filter) } label: {
            BrowseRow(title, symbol: symbol) {
                if let count { Text(count.formatted()).foregroundStyle(.secondary) }
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: Printer

    private func printer(_ printer: SearchBrowseState.Printer) -> some View {
        BrowseGroup("Printer") {
            // The lists take the printer's loaders, which a route value can't carry; and a
            // destination can't sit in this lazy grid, so these rows keep the closure form.
            if printer.offers(.fileUploading) {
                NavigationLink {
                    if rebuilt { PrinterFilesListView(printer: printer) } else { PrinterListPage.files(printer) }
                } label: {
                    BrowseRow("Files", symbol: "doc.text", subtitle: String(localized: "On \(printer.name)"))
                }
            }
            if printer.offers(.macroRunning) {
                NavigationLink {
                    if rebuilt { PrinterMacrosListView(printer: printer) } else { PrinterListPage.macros(printer) }
                } label: { BrowseRow("Macros", symbol: "number") }
            }
            if printer.offers(.jobHistory) {
                NavigationLink {
                    if rebuilt { PrinterHistoryListView(printer: printer) } else { PrinterListPage.history(printer) }
                } label: { BrowseRow("History", symbol: "clock") }
            }
        }
    }

    // MARK: Help

    @ViewBuilder private var help: some View {
        if !helpPages.isEmpty {
            BrowseGroup("Help") {
                ForEach(helpPages) { page in
                    NavigationLink { HelpView(page) } label: { BrowseRow(Text(verbatim: page.title), symbol: "book") }
                }
            }
        }
    }
}

/// A Browse section's title.
private struct BrowseHeader: View {
    let title: LocalizedStringKey
    init(_ title: LocalizedStringKey) { self.title = title }

    var body: some View {
        Text(title).font(.title3.bold()).accessibilityAddTraits(.isHeader)
    }
}

/// A titled group of rows on a rounded background, like an inset grouped list's section; used
/// instead of a `List` so the groups can sit side by side in a grid on wider windows.
private struct BrowseGroup<Content: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder var content: Content

    init(_ title: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            BrowseHeader(title)
            VStack(spacing: 0) {
                // Rows keep the primary colour; a row's own button (Sign In) keeps its style.
                Group(subviews: content) { rows in
                    ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                        if index > 0 { Divider().padding(.leading, 52) }
                        row
                    }
                }
            }
            .buttonStyle(.plain)
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: Tokens.Radius.l))
        }
    }
}

/// One row: a symbol, a title with an optional line under it, something at the end and a
/// chevron when the row opens a page.
private struct BrowseRow<Trailing: View>: View {
    let title: Text
    let symbol: String
    var subtitle: String?
    var chevron = true
    @ViewBuilder var trailing: Trailing

    init(_ title: LocalizedStringKey, symbol: String, subtitle: String? = nil, chevron: Bool = true,
         @ViewBuilder trailing: () -> Trailing = { EmptyView() }) {
        self.init(Text(title), symbol: symbol, subtitle: subtitle, chevron: chevron, trailing: trailing)
    }

    init(_ title: Text, symbol: String, subtitle: String? = nil, chevron: Bool = true,
         @ViewBuilder trailing: () -> Trailing = { EmptyView() }) {
        self.title = title
        self.symbol = symbol
        self.subtitle = subtitle
        self.chevron = chevron
        self.trailing = trailing()
    }

    var body: some View {
        HStack(spacing: Tokens.Spacing.m) {
            Image(systemName: symbol)
                .foregroundStyle(.tint)
                .frame(width: 28)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                title.foregroundStyle(.primary).multilineTextAlignment(.leading)
                if let subtitle { Text(subtitle).font(.caption).foregroundStyle(.secondary) }
            }
            Spacer(minLength: Tokens.Spacing.s)
            trailing
            if chevron {
                Image(systemName: "chevron.forward").font(.footnote.bold()).foregroundStyle(.tertiary).accessibilityHidden(true)
            }
        }
        .padding(.horizontal, Tokens.Spacing.l)
        .padding(.vertical, Tokens.Spacing.m)
        .frame(minHeight: 44)
        .contentShape(.rect)
    }
}

/// A category as a tile: its symbol large and its title, opening the category's page.
private struct CategoryTile: View {
    let category: CatalogCategory

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            Text(category.title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            Spacer(minLength: 0)
            Image(systemName: CategoryStyle.symbol(category.id))
                .font(.title)
                .foregroundStyle(.tint)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .accessibilityHidden(true)
        }
        .padding(Tokens.Spacing.m)
        .frame(minHeight: 88)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: Tokens.Radius.l))
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}
