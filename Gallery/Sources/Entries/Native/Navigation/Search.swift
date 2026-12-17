// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension NavigationEntries {
    static let search = GalleryEntry(
        id: "native.search", name: "Search",
        summary: "Find models, printers and prints, with scopes, tokens and suggestions.",
        group: .navigation, layer: .native,
        variants: [Variant("field", "Field"), Variant("tab", "As a Tab"), Variant("scopes", "Scopes"),
                   Variant("tokens", "Tokens"), Variant("suggestions", "Suggestions")],
        states: [.full, .empty],
        controls: [.textLength],
        rules: [11, 22],
        builtFrom: [".searchable(text:tokens:isPresented:)", "Tab(value:role: .search)", ".searchTabInOwnCircle()", ".searchScopes",
                    ".searchSuggestions", ".searchCompletion", "ContentUnavailableView.search(text:)"],
        usedIn: ["Search", "Library", "Discover", "A printer's files"],
        whenToUse: "Whenever a list is long enough to hunt through: a field on the list itself, and Search as its own tab for the whole app. Scopes narrow by kind, tokens pin exact filters such as a material, and suggestions help before typing.",
        whenNotToUse: "Not for a handful of rows that fit on screen, and not as a filter UI of our own: scopes, tokens and suggestions are the system's.",
        motion: "The field rises above the keyboard with a close circle while it's focused; scopes slide in under it; results change in place. With Reduce Motion they fade.",
        snippet: """
        .searchable(text: $query, tokens: $tokens, prompt: "Models, printers, prints") { token in
            Label(token.name, systemImage: token.systemImage)
        }
        .searchScopes($scope) { ForEach(SearchScope.allCases) { Text($0.name).tag($0) } }
        .searchSuggestions { ForEach(recents) { Text($0).searchCompletion($0) } }
        """,
        stage: .screen, backdrop: .plain
    ) { context in
        SearchStage(context: context)
            .id("\(context.variant).\(context.state.rawValue)")
    }
}

private enum Kind: String, CaseIterable, Hashable {
    case all, models, printers, prints

    var name: String {
        switch self {
        case .all: "All"
        case .models: "Models"
        case .printers: "Printers"
        case .prints: "Prints"
        }
    }
}

private struct Item: Identifiable {
    let id: String
    let kind: Kind
    let title: String
    let detail: String
    let systemImage: String
    let color: Color
    /// What a token can match: a material or a printer's name.
    let tags: [String]

    static let all: [Item] =
        Samples.models.map {
            Item(id: "m.\($0.id)", kind: .models, title: $0.name, detail: "\($0.material) · \($0.grams) g · \($0.license)",
                 systemImage: $0.systemImage, color: $0.color, tags: [$0.material])
        }
        + Samples.printers.map {
            Item(id: "p.\($0.id)", kind: .printers, title: $0.name, detail: "\($0.model) · \($0.connector)",
                 systemImage: $0.systemImage, color: $0.color, tags: [$0.name])
        }
        + Samples.prints.map {
            Item(id: "j.\($0.id)", kind: .prints, title: $0.model, detail: "\($0.printer) · \($0.date)",
                 systemImage: "clock", color: .gray, tags: [$0.printer])
        }
}

private struct Token: Identifiable, Hashable {
    let id: String
    let name: String
    let systemImage: String

    static let suggested = [
        Token(id: "PLA", name: "PLA", systemImage: "circle.dotted.circle"),
        Token(id: "PETG", name: "PETG", systemImage: "circle.dotted.circle"),
        Token(id: "Ender 3 Pro", name: "Ender 3 Pro", systemImage: "printer"),
    ]
}

private struct SearchStage: View {
    let context: EntryContext
    @State private var tab = NavigationEntries.ShellTab.search
    @State private var query: String
    @State private var tokens: [Token]
    @State private var presented = false
    @Environment(\.isGallerySnapshot) private var isSnapshot

    init(context: EntryContext) {
        self.context = context
        _query = State(initialValue: context.state == .empty ? "unicorn" : "")
        _tokens = State(initialValue: context.variant == "tokens" ? [Token.suggested[0]] : [])
    }

    var body: some View {
        if context.variant == "tab" {
            // Selecting the search tab activates its field with UIKit's own animation, which a
            // snapshot would catch part-way; snapshots show the tab bar from Discover instead.
            TabView(selection: isSnapshot ? .constant(.discover) : $tab) {
                ForEach([NavigationEntries.ShellTab.discover, .create, .library, .printer]) { tab in
                    Tab(context.text(tab.title), systemImage: tab.systemImage, value: tab) {
                        NavigationEntries.ShellPage(tab: tab, context: context, options: NavigationEntries.ShellOptions())
                    }
                }
                Tab(value: NavigationEntries.ShellTab.search, role: .search) {
                    SearchPage(context: context, query: $query, tokens: $tokens, presented: $presented)
                }
            }
            .modifier(SearchField(context: context, place: .tabView, query: $query, tokens: $tokens, presented: $presented))
            .searchTabInOwnCircle()
        } else {
            SearchPage(context: context, query: $query, tokens: $tokens, presented: $presented)
        }
    }
}

/// The field, with its tokens. As a search tab's, it's in one of its two places by size class
/// (`SearchFieldPlace`): on the tab view at compact width, on the page's bar drawer at regular
/// width. On its own page, the stage can open it (`isPresented`).
private struct SearchField: ViewModifier {
    let context: EntryContext
    /// Where this one sits when Search is a tab; nil on a page of its own.
    let place: SearchFieldPlace?
    @Binding var query: String
    @Binding var tokens: [Token]
    @Binding var presented: Bool
    @Environment(\.horizontalSizeClass) private var sizeClass

    private var prompt: Text { Text(context.text("Models, printers, prints")) }

    func body(content: Content) -> some View {
        if let place, !place.carries(in: sizeClass) {
            content
        } else if place == .tabView {
            content.searchable(text: $query, tokens: $tokens, prompt: prompt) { token in
                Label(context.text(token.name), systemImage: token.systemImage)
            }
        } else if place == .page {
            content.searchable(text: $query, tokens: $tokens, placement: .navigationBarDrawer(displayMode: .always),
                               prompt: prompt) { token in
                Label(context.text(token.name), systemImage: token.systemImage)
            }
        } else {
            content.searchable(text: $query, tokens: $tokens, isPresented: $presented, prompt: prompt) { token in
                Label(context.text(token.name), systemImage: token.systemImage)
            }
        }
    }
}

private struct SearchPage: View {
    let context: EntryContext
    @Binding var query: String
    @Binding var tokens: [Token]
    @Binding var presented: Bool
    @State private var scope: Kind
    @Environment(\.presentsOnAppear) private var presentsOnAppear
    @Environment(\.isGallerySnapshot) private var isSnapshot

    init(context: EntryContext, query: Binding<String>, tokens: Binding<[Token]>, presented: Binding<Bool>) {
        self.context = context
        _query = query
        _tokens = tokens
        _presented = presented
        _scope = State(initialValue: context.variant == "scopes" ? .models : .all)
    }

    /// Search opens by itself on the stage where its parts only show while searching.
    private var presentsSearch: Bool {
        ["scopes", "tokens", "suggestions"].contains(context.variant) || context.state == .empty
    }

    private var results: [Item] {
        Item.all.filter { item in
            (scope == .all || item.kind == scope)
                && (query.isEmpty || item.title.localizedStandardContains(query) || item.detail.localizedStandardContains(query))
                && tokens.allSatisfy { token in item.tags.contains(token.id) }
        }
    }

    private var isSearching: Bool { !query.isEmpty || !tokens.isEmpty || presented }

    private var offersSuggestions: Bool { ["suggestions", "tab", "tokens"].contains(context.variant) }

    /// The tokens not yet in the field that match what's typed.
    private var suggestedTokens: [Token] {
        Token.suggested.filter { !tokens.contains($0) && (query.isEmpty || $0.name.localizedStandardContains(query)) }
    }

    var body: some View {
        NavigationStack {
            page
                .navigationTitle(Text(context.text(context.variant == "field" ? "Library" : "Search")))
                .modifier(Scopes(enabled: context.variant == "scopes", scope: $scope, context: context))
                // Suggestions narrow as the person types, and a search with no results suggests
                // nothing, so the page's "No Results" shows instead of them (SWIFTUI-50).
                .searchSuggestions {
                    if offersSuggestions && !results.isEmpty {
                        if query.isEmpty {
                            ForEach(["benchy", "gridfinity", "cable clip"], id: \.self) { recent in
                                Label(context.text(recent), systemImage: "clock.arrow.circlepath")
                                    .searchCompletion(recent)
                            }
                        }
                        ForEach(suggestedTokens) { token in
                            Label(context.text("Filter by \(token.name)"), systemImage: token.systemImage)
                                .searchCompletion(token)
                        }
                    }
                }
                .accessibilityIdentifier(context.id("search"))
        }
        .onAppear {
            if presentsOnAppear && presentsSearch && !isSnapshot { presented = true }
        }
    }

    /// The page, with its field.
    private var page: some View {
        content.modifier(SearchField(context: context, place: context.variant == "tab" ? .page : nil,
                                     query: $query, tokens: $tokens, presented: $presented))
    }

    @ViewBuilder private var content: some View {
        if results.isEmpty {
            ContentUnavailableView.search(text: query)
        } else if context.variant == "tab" && !isSearching {
            browse
        } else {
            List {
                ForEach([Kind.models, .printers, .prints], id: \.self) { kind in
                    let items = results.filter { $0.kind == kind }
                    if !items.isEmpty {
                        Section {
                            ForEach(items) { item in row(item) }
                        } header: {
                            Text(context.text(kind.name))
                        }
                    }
                }
            }
        }
    }

    private var browse: some View {
        List {
            Section {
                ForEach([Kind.models, .printers, .prints], id: \.self) { kind in
                    Label(context.text(kind.name), systemImage: kind == .models ? "cube" : kind == .printers ? "printer" : "clock")
                }
            } header: {
                Text(context.text("Browse"))
            }
            Section {
                ForEach(Token.suggested) { token in
                    Label(context.text(token.name), systemImage: token.systemImage)
                }
            } header: {
                Text(context.text("Filters"))
            }
        }
    }

    private func row(_ item: Item) -> some View {
        HStack(spacing: Tokens.Spacing.m) {
            IconTile(systemImage: item.systemImage, color: item.color)
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(context.text(item.title))
                Text(context.text(item.detail)).font(.subheadline).foregroundStyle(.secondary)
            }
        }
    }
}

private struct Scopes: ViewModifier {
    let enabled: Bool
    @Binding var scope: Kind
    let context: EntryContext

    func body(content: Content) -> some View {
        if enabled {
            content.searchScopes($scope, activation: .onSearchPresentation) {
                ForEach(Kind.allCases, id: \.self) { kind in
                    Text(context.text(kind.name)).tag(kind)
                }
            }
        } else {
            content
        }
    }
}
