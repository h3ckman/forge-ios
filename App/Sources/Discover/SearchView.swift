// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import ForgeUI
import SwiftUI

/// Search across Thingforge (forge D-33): every catalogue source at once (Featured, Originals,
/// Saved, your projects, and each connected site), grouped by source so every result says
/// where it's from, then help pages. Sources answer as they're ready; a slow or signed-out
/// site never holds up the rest. Before a query it lists help topics as suggestions.
struct SearchView: View {
    var model: DiscoverModel = .shared
    @Environment(\.appGuides) private var guides
    @State private var router = AppRouter.shared
    @State private var query = ""
    @State private var groups: [FederatedSearch.Group] = []
    @State private var searching = false
    @State private var scope: Scope = .all

    /// Which sources a search asks: all of them, Thingforge's own, or one site.
    enum Scope: Hashable {
        case all, thingforge
        case site(CatalogSourceID)

        func includes(_ source: CatalogSource) -> Bool {
            switch self {
            case .all: true
            case .thingforge: source.kind != .site
            case .site(let id): source.id == id
            }
        }
    }

    /// The signed-in sites, each a scope; none means no scope bar.
    private var sites: [CatalogSource] { model.catalog.sources.filter { $0.kind == .site } }

    /// How many results each source shows before See All.
    static let perSource = 5

    private var trimmed: String { query.trimmingCharacters(in: .whitespaces) }

    private var pages: [HelpPage] {
        (guides.map { Array($0.content.helpPages.values) } ?? []).sorted { $0.title < $1.title }
    }

    private var helpMatches: [HelpPage] {
        guard !trimmed.isEmpty else { return pages }
        return pages.filter { $0.title.localizedCaseInsensitiveContains(trimmed) || $0.markdown.localizedCaseInsensitiveContains(trimmed) }
    }

    /// Groups in the catalogue's source order.
    private var ordered: [FederatedSearch.Group] {
        let order = model.catalog.sources.map(\.id)
        return groups.sorted { (order.firstIndex(of: $0.id) ?? .max) < (order.firstIndex(of: $1.id) ?? .max) }
    }

    private var nothingFound: Bool {
        !trimmed.isEmpty && !searching && helpMatches.isEmpty && groups.allSatisfy { $0.items.isEmpty && $0.error == nil }
    }

    var body: some View {
        List {
            if !trimmed.isEmpty {
                ForEach(ordered) { group in
                    if !group.items.isEmpty || group.error != nil { section(group) }
                }
            }
            if !helpMatches.isEmpty && (scope == .all || trimmed.isEmpty) {
                Section(trimmed.isEmpty ? "Help topics" : "Help") {
                    ForEach(helpMatches) { page in
                        NavigationLink { HelpView(page) } label: { Label(page.title, systemImage: "book") }
                    }
                }
            }
        }
        .overlay {
            if nothingFound {
                ContentUnavailableView.search(text: trimmed)
            } else if trimmed.isEmpty && helpMatches.isEmpty {
                ContentUnavailableView("Search Thingforge", systemImage: "magnifyingglass",
                                       description: Text("Find models, shapes, your projects and help."))
            }
        }
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Models, projects and help")
        .searchScopes($scope, activation: .onTextEntry) {
            if !sites.isEmpty {
                Text("All").tag(Scope.all)
                Text("Thingforge").tag(Scope.thingforge)
                ForEach(sites) { site in Text(site.name).tag(Scope.site(site.id)) }
            }
        }
        .onChange(of: sites.map(\.id)) { _, ids in
            if case .site(let id) = scope, !ids.contains(id) { scope = .all }
        }
        .catalogDestinations(model)
        .task(id: SearchKey(text: trimmed, scope: scope)) { await search(trimmed) }
    }

    private func section(_ group: FederatedSearch.Group) -> some View {
        Section {
            ForEach(group.items.prefix(Self.perSource)) { item in row(item) }
            if let error = group.error { Text(Self.explain(error, source: group.source)).foregroundStyle(.secondary) }
        } header: {
            HStack(alignment: .firstTextBaseline) {
                Text(group.source.name)
                Spacer()
                if group.items.count > Self.perSource || group.next != nil {
                    NavigationLink("See All", value: CatalogRoute.list(title: group.source.name, source: group.id, query: CatalogQuery(text: trimmed)))
                        .font(.subheadline)
                        .textCase(nil)
                }
            }
        } footer: {
            if let attribution = group.source.attribution { Text(attribution) }
        }
    }

    @ViewBuilder private func row(_ item: CatalogItem) -> some View {
        let label = HStack(spacing: Tokens.Spacing.m) {
            CatalogArtwork(item: item, model: model)
                .frame(width: 64)
                .clipShape(.rect(cornerRadius: Tokens.Radius.s))
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(item.title).foregroundStyle(.primary)
                Group {
                    if item.source == .recent {
                        Text(item.summary ?? "")
                    } else {
                        // Thingiverse listings carry no licence; the model page loads it.
                        let licence: String? = item.license.isPublicDomain ? String(localized: "Public domain")
                            : item.license.isKnown || item.license.name != CatalogLicense.unknown.name ? item.license.name : nil
                        Text([item.creator?.name, licence].compactMap { $0 }.joined(separator: " · "))
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
        if item.source == .recent {
            Button {
                router.project = item.pageURL
                router.tab = .projects
            } label: { label }
            .tint(.primary)
        } else {
            NavigationLink(value: CatalogRoute.item(item)) { label }
                .badge(fitBadge(item))
        }
    }

    /// Whether the model fits the selected printer, when both sizes are known.
    private func fitBadge(_ item: CatalogItem) -> Text? {
        switch model.fit(item.printSize) {
        case .fits?: Text("Fits").foregroundStyle(.green)
        case .fitsTurned?: Text("Fits turned")
        case .tooBig?: Text("Too big").foregroundStyle(.orange)
        case nil: nil
        }
    }

    private func search(_ text: String) async {
        groups = []
        guard !text.isEmpty else { return }
        // Wait for typing to pause before asking every source.
        try? await Task.sleep(for: .milliseconds(250))
        guard !Task.isCancelled else { return }
        searching = true
        defer { searching = false }
        var search = model.catalog.search
        search.providers = search.providers.filter { scope.includes($0.source) }
        for await group in search.stream(CatalogQuery(text: text, pageSize: Self.perSource + 1)) {
            guard !Task.isCancelled else { return }
            groups.append(group)
        }
    }

    private struct SearchKey: Hashable {
        var text: String
        var scope: Scope
    }

    static func explain(_ error: CatalogError, source: CatalogSource) -> String {
        switch error {
        case .needsSignIn: String(localized: "Sign in to \(source.name) in Settings to search it too.")
        case .rateLimited: String(localized: "\(source.name) asked us to slow down. Try again in a minute.")
        case .timedOut: String(localized: "\(source.name) didn't answer in time.")
        case .notFound, .unsupported, .unavailable: String(localized: "\(source.name) couldn't search right now.")
        }
    }
}
