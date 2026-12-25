// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import ForgeUI
import PrinterKit
import ProjectFormat
import SwiftUI

/// The Search tab (forge D-33; `docs/features/discover.md` › Search): the landing before anything
/// is typed, the results once something is. Its field is on the search tab at compact width and in
/// this page's drawer at regular width (`AppSearchField`); scopes go under whichever one shows.
/// Another tab's Search Everywhere fills the field (`AppRouter.searchQuery`). Works with no
/// printer, no sites and no projects (D-36).
struct SearchPageView: View {
    @Binding var text: String
    let model: DiscoverModel
    let router: AppRouter
    let sites: DiscoverSites
    let sourcesRequest: DiscoverSourcesRequest
    let projects: ProjectsStore
    let printers: PrinterLibrary
    /// What the landing lists; `nil` reads it from the app's stores.
    var browseState: SearchBrowseState?
    /// Results already in hand for a query (previews and tests).
    var found: (query: String, groups: [FederatedSearch.Group])?
    @Environment(PrinterStore.self) private var printerStore: PrinterStore?
    @Environment(LibraryDetails.self) private var details: LibraryDetails?
    @AppStorage(SearchRecents.key) private var recents = SearchRecents()
    @State private var scope: SearchScope = .all
    @Namespace private var zoom

    /// The signed-in sites, each a scope; none means no scope bar.
    private var signedInSites: [CatalogSource] { model.catalog.sources.filter { $0.kind == .site } }

    private var trimmed: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var state: SearchBrowseState {
        browseState ?? .live(sites: sites, projects: projects, details: details?.details ?? [:], printers: printers, store: printerStore)
    }

    /// The projects whose scans the landing counts.
    private var counted: [Project] {
        guard browseState == nil, case .loaded(let library) = projects.state else { return [] }
        return library.allProjects
    }

    var body: some View {
        content
            .modifier(AppSearchField(place: .page, text: $text,
                                     prompt: Text("Models, Library, Printer and Help", tableName: "Search", comment: "Search's field: what it searches")))
            .searchScopes($scope, activation: .onTextEntry) {
                if !signedInSites.isEmpty {
                    Text("All", tableName: "Search", comment: "Search scope: every source").tag(SearchScope.all)
                    Text("Thingforge", tableName: "Search", comment: "Search scope: Thingforge's own sources").tag(SearchScope.thingforge)
                    ForEach(signedInSites) { site in Text(verbatim: site.name).tag(SearchScope.site(site.id)) }
                }
            }
            .onChange(of: signedInSites.map(\.id)) { _, ids in
                if case .site(let id) = scope, !ids.contains(id) { scope = .all }
            }
            .onChange(of: router.searchQuery, initial: true) {
                if let query = router.takeSearchQuery() { text = query }
            }
            .onChange(of: sites.on, initial: true) { DiscoverSignInTip.update() }
            .rebuiltCatalogDestinations(model: model, zoom: zoom, projects: projects, sites: sites, sourcesRequest: sourcesRequest)
            .modifier(SearchDestinations(text: $text, sites: sites, projects: projects, printers: printers, printer: browseState?.printer))
            .rebuiltDiscoverSourcesSheet(active: router.tab == .search || browseState != nil, request: sourcesRequest, sites: sites)
            .task { if case .loading = model.home { await model.load() } }
            .task(id: counted.map(\.url)) { await details?.load(counted, location: projects.location(of:)) }
    }

    @ViewBuilder private var content: some View {
        if trimmed.isEmpty {
            SearchLandingView(model: model, state: state, helpPages: HelpPage.all, recents: recents, sourcesRequest: sourcesRequest,
                              zoom: zoom, search: { text = $0 }, clearRecents: { recents.clear() })
        } else {
            SearchResultsView(query: trimmed, scope: scope, model: model, projects: projects, state: state,
                              sourcesRequest: sourcesRequest, found: found, opened: { recents.add(trimmed) })
                // Leaving the results for a page they opened (a model, a source's See All) keeps
                // the query; switching tabs or clearing the field doesn't.
                .onDisappear {
                    if router.tab == .search, !trimmed.isEmpty { recents.add(trimmed) }
                }
        }
    }
}
