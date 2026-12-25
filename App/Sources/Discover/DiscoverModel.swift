// SPDX-License-Identifier: AGPL-3.0-only
import Diagnostics
import CatalogKit
import Foundation
import Observation
import PrinterKit
import ProjectFormat
import SwiftUI

/// Discover's state (forge D-33, `docs/features/discover.md`): the catalogue with its sources, what the
/// home shows, what the person saved, and the printer to check sizes against. Works with no
/// printer and no projects (D-36); nothing leaves the device except card pictures and
/// downloads, fetched from each item's own source (D-24).
@MainActor @Observable
final class DiscoverModel {
    static let shared: DiscoverModel = {
        let sites = DiscoverSites.shared
        let model = DiscoverModel(sites: sites.providers, filter: sites.filter, offeredSites: sites.sites.map(\.name))
        sites.onChange = { [weak model] in model?.setSites(sites.providers, filter: sites.filter) }
        return model
    }()

    struct CategoryEntry: Identifiable, Hashable {
        var category: CatalogCategory
        var sources: [CatalogSourceID]
        var id: String { category.id }
    }

    enum HomeState { case loading, loaded(CatalogHome) }

    private(set) var catalog: Catalog
    /// Thingforge's own sources and the person's; sites join after them.
    @ObservationIgnored private var ownProviders: [any CatalogProvider] = []
    /// The sites in the catalogue now, and what the person hid, for rebuilding it.
    @ObservationIgnored private var sites: [any CatalogProvider] = []
    @ObservationIgnored private var filter = CatalogContentFilter()
    /// Whether the Originals built on the device carry their size yet (`BuiltOriginal.sized`).
    @ObservationIgnored private var originalsAreSized = false
    let saved: SavedItems
    /// Thingforge's own content, for the Featured list's date and the categories.
    let content: CatalogContent?
    private(set) var home: HomeState = .loading
    /// The sources whose home failed on the last load, and why.
    private(set) var failures: [CatalogSourceID: CatalogError] = [:]
    /// The home in the order it shows: heroes and short shelves.
    private(set) var shelves = DiscoverHomeContent()
    /// The other sites this build can reach (`DiscoverSites`), signed in or not.
    let offeredSites: [String]
    private(set) var categories: [CategoryEntry] = []
    private(set) var savedItems: [CatalogItem] = []
    /// The person's latest projects, for Continue.
    private(set) var recentProjects: [CatalogItem] = []
    private var covers: [CatalogItem.ID: ProjectFile] = [:]
    /// False in snapshot tests and previews: cards show their placeholder, not a network image.
    var loadsImages = true
    /// Overrides the selected printer's build volume (tests and previews).
    var bedOverride: (name: String, volume: Dimensions)?

    /// `projects` lists the person's projects newest first; `savedFile` nil keeps Saved in memory.
    /// `sites` are the other sites the person turned on (`DiscoverSites`), after Thingforge's own.
    init(content: CatalogContent? = try? CatalogContent.bundled(), savedFile: URL? = DiscoverModel.defaultSavedFile,
         projects: @escaping @MainActor () -> [Project] = DiscoverModel.storeProjects,
         sites: [any CatalogProvider] = [], filter: CatalogContentFilter = .init(), offeredSites: [String] = []) {
        self.content = content
        self.offeredSites = offeredSites
        saved = SavedItems(file: savedFile)
        let recent = ListProvider(source: CatalogSource(id: .recent, name: String(localized: "Your projects"), kind: .personal)) {
            await MainActor.run { projects().map(DiscoverModel.item(for:)) }
        }
        var providers: [any CatalogProvider] = []
        if let content {
            providers.append(FeaturedProvider(content: content, name: String(localized: "Featured")))
            providers.append(OriginalsProvider(content: content, name: String(localized: "Thingforge Originals")))
        }
        providers.append(SavedProvider(store: saved, name: String(localized: "Saved")))
        providers.append(recent)
        catalog = Catalog(providers: providers + sites, filter: filter)
        self.projects = projects
        ownProviders = providers
        self.sites = sites
        self.filter = filter
    }

    /// The person turned a site on or off, or hid something: rebuild and reload.
    func setSites(_ sites: [any CatalogProvider], filter: CatalogContentFilter) {
        self.sites = sites
        self.filter = filter
        catalog = Catalog(providers: ownProviders + sites, filter: filter)
        Task { await load() }
    }

    /// Gives the Originals built on the device their size, from Sampo3D's core, once, so their
    /// cards say whether they fit the printer as the downloaded ones do.
    private func sizeOriginals() async {
        guard !originalsAreSized, var content else { return }
        originalsAreSized = true
        content.originals = await BuiltOriginal.sized(content.originals)
        ownProviders = ownProviders.map { provider in
            provider is OriginalsProvider ? OriginalsProvider(content: content, name: String(localized: "Thingforge Originals")) : provider
        }
        catalog = Catalog(providers: ownProviders + sites, filter: filter)
    }

    @ObservationIgnored private let projects: @MainActor () -> [Project]

    nonisolated static var defaultSavedFile: URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("Discover/saved.json")
    }

    /// The projects in `ProjectsStore`, the most recently changed first.
    static func storeProjects() -> [Project] {
        guard case .loaded(let library) = ProjectsStore.shared.state else { return [] }
        return library.allProjects.sorted { ($0.lastModified ?? .distantPast) > ($1.lastModified ?? .distantPast) }
    }

    func load() async {
        let interval = Signposts.begin("catalogue.home", .catalogue)
        defer { interval.end() }
        await sizeOriginals()
        let (home, failures) = await catalog.home()
        self.failures = failures
        self.home = .loaded(home)
        shelves = DiscoverHomeContent(home: home, sources: catalog.sources)
        let order = content?.categories.map(\.id) ?? []
        categories = await catalog.categories()
            .map { CategoryEntry(category: $0.category, sources: $0.sources) }
            .sorted { (order.firstIndex(of: $0.id) ?? .max) < (order.firstIndex(of: $1.id) ?? .max) }
        await refreshPersonal()
        // Library reads the folders when it first shows; Continue needs them sooner.
        if self === Self.shared {
            await ProjectsStore.shared.refresh()
            await refreshPersonal()
        }
    }

    func refreshPersonal() async {
        savedItems = await saved.items
        let recent = projects().prefix(DiscoverHomeContent.shelfLength).map { ($0, Self.item(for: $0)) }
        recentProjects = recent.map(\.1)
        covers = Dictionary(recent.compactMap { project, item in LibraryItem.project(project).coverFile.map { (item.id, $0) } },
                            uniquingKeysWith: { first, _ in first })
    }

    /// The file whose picture stands for a recent project, as Library's card shows it.
    func cover(of item: CatalogItem) -> ProjectFile? { covers[item.id] }

    /// Whether any other site is signed in, so it joined the catalogue.
    var hasSignedInSite: Bool { catalog.sources.contains { $0.kind == .site } }

    /// Whether to invite the person to sign in to a site: some can be reached, none is signed in.
    var invitesSignIn: Bool { !offeredSites.isEmpty && !hasSignedInSite }

    func isSaved(_ item: CatalogItem) -> Bool { savedItems.contains { $0.id == item.id } }

    func toggleSaved(_ item: CatalogItem) async {
        if isSaved(item) { try? await saved.remove(item.id) } else { try? await saved.save(item) }
        savedItems = await saved.items
    }

    var featuredUpdated: Date? {
        content.flatMap { try? Date($0.featured.updated, strategy: .iso8601.year().month().day()) }
    }

    /// The source's name and kind; a site that isn't set up on this device (a model saved
    /// earlier, say) still has its name.
    func source(_ id: CatalogSourceID) -> CatalogSource? {
        catalog.provider(for: id)?.source ?? [MyMiniFactoryProvider.source, ThingiverseProvider.source].first { $0.id == id }
    }

    // MARK: The printer

    /// The selected printer's name and build volume, when it has one.
    var bed: (name: String, volume: Dimensions)? {
        if let bedOverride { return bedOverride }
        guard let printer = PrinterLibrary.shared.selected, let v = printer.machine.buildVolume else { return nil }
        return (printer.name, Dimensions(x: v.x, y: v.y, z: v.z))
    }

    func fit(_ size: Dimensions?) -> Dimensions.Fit? {
        guard let size, let bed else { return nil }
        return size.fit(in: bed.volume)
    }

    // MARK: Projects as catalogue items

    nonisolated static func item(for project: Project) -> CatalogItem {
        var summary: [String] = []
        if project.modelCount > 0 { summary.append(String(AttributedString(localized: "^[\(project.modelCount) model](inflect: true)").characters)) }
        if project.gcodeCount > 0 { summary.append(String(AttributedString(localized: "^[\(project.gcodeCount) G-code file](inflect: true)").characters)) }
        return CatalogItem(
            id: .init(source: .recent, key: project.url.path),
            title: project.name,
            summary: summary.joined(separator: " · "),
            license: CatalogLicense(id: "unknown", name: String(localized: "Your project")),
            pageURL: project.url,
            published: project.lastModified
        )
    }
}

extension Project {
    /// When anything in it last changed.
    var lastModified: Date? { files.compactMap(\.modified).max() }
}
