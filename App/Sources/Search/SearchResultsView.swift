// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import ForgeUI
import PrinterKit
import ProjectStore
import SwiftUI

/// Search's results, as News and TV list theirs: the top result big, then Your Library, each
/// source in its own section with See All and its attribution, the printer's files and help.
/// Every source is asked at once once typing pauses, and each section appears as its source
/// answers; a slow or signed-out site never holds up the rest, and one that fails keeps its
/// section with the way back.
struct SearchResultsView: View {
    /// The trimmed text.
    let query: String
    let scope: SearchScope
    let model: DiscoverModel
    let projects: ProjectsStore
    let state: SearchBrowseState
    let sourcesRequest: DiscoverSourcesRequest
    /// Results already in hand for a query, as previews and tests give them.
    var found: (query: String, groups: [FederatedSearch.Group])?
    /// A result that leaves Search (a project in Library) was opened: the query is kept.
    var opened: () -> Void = {}
    @Environment(AppRouter.self) private var router
    @State private var groups: [FederatedSearch.Group] = []
    /// The sources asked for the current text, so the rest are named while they're out.
    @State private var asked: [CatalogSource] = []
    @State private var finished = false
    @State private var retrying: Set<CatalogSourceID> = []
    /// The printer's files, read once per printer when a search first needs them.
    @State private var printerFiles: (printer: String, files: [RemoteFile])?
    @State private var width: CGFloat = 0

    private var layout: SearchResultsLayout {
        let files = printerFiles.flatMap { $0.printer == state.printer?.name ? $0.files : nil } ?? []
        return SearchResultsLayout(query: query, groups: groups, order: model.catalog.sources.map(\.id), scope: scope,
                                   printerFiles: files, helpPages: HelpPage.all)
    }

    /// The sources still out, in the catalog's order.
    private var pending: [CatalogSource] {
        guard !finished else { return [] }
        let answered = Set(groups.map(\.id))
        return asked.filter { !answered.contains($0.id) }
    }

    var body: some View {
        let layout = layout
        Group {
            if finished && layout.isEmpty {
                ContentUnavailableView.search(text: query)
            } else if layout.isEmpty {
                placeholder
            } else {
                results(layout)
            }
        }
        .task(id: SearchKey(text: query, scope: scope)) { await search() }
        .task(id: state.printer?.name) { await loadPrinterFiles() }
        .accessibilityIdentifier("search.results")
    }

    // MARK: The results

    private func results(_ layout: SearchResultsLayout) -> some View {
        List {
            if let top = layout.top {
                Section {
                    NavigationLink(value: CatalogRoute.item(top)) {
                        TopResultRow(Text(verbatim: top.title), subtitle: Text(verbatim: topLine(top)),
                                     kind: Text("Model", tableName: "Search", comment: "Top result: the kind of thing it is")) {
                            CatalogArtwork(item: top, model: model, aspect: 1)
                        } action: {
                            EmptyView()
                        }
                    }
                    .accessibilityIdentifier("search.top")
                } header: {
                    Text("Top Result", tableName: "Search", comment: "Search results: the best match's section")
                }
            }
            if !layout.library.isEmpty { librarySection(layout) }
            ForEach(layout.sources) { sourceSection($0) }
            if !layout.printerFiles.isEmpty, let printer = state.printer { printerSection(layout, printer: printer) }
            if !layout.help.isEmpty {
                Section {
                    ForEach(layout.help) { page in
                        NavigationLink(value: SearchRoute.help(page.topic)) {
                            Label { Text(verbatim: page.title) } icon: { Image(systemName: "book") }
                        }
                    }
                } header: {
                    Text("Help", tableName: "Search", comment: "Search results: help pages")
                }
            }
            if !pending.isEmpty {
                Section {
                    ProgressView {
                        Text("Searching \(pending.map(\.name).formatted(.list(type: .and)))…", tableName: "Search",
                             comment: "Search results: the sources that haven't answered yet")
                    }
                    .progressViewStyle(.circular)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("search.pending")
                }
            }
        }
        .listStyle(.insetGrouped)
        .contentMargins(.horizontal, readableMargin, for: .scrollContent)
        .onGeometryChange(for: CGFloat.self, of: \.size.width) { width = $0 }
    }

    /// At most the medium width, centered, on a wide window; nil keeps the inset list's own
    /// margins, which a zero margin would take away.
    private var readableMargin: CGFloat? {
        width > Tokens.Layout.Width.medium ? (width - Tokens.Layout.Width.medium) / 2 : nil
    }

    private func librarySection(_ layout: SearchResultsLayout) -> some View {
        Section {
            ForEach(layout.library) { item in
                Button {
                    opened()
                    if let url = item.pageURL { router.show(project: url) } else { router.showLibrary(.all) }
                } label: {
                    if let url = item.pageURL, let project = projects.project(at: url) {
                        LibraryRowView(item: .project(project), store: projects, details: nil)
                    } else {
                        MediaRow(Text(verbatim: item.title), subtitle: item.summary.map { Text(verbatim: $0) }) {
                            Image(systemName: "folder").font(.title2).foregroundStyle(.secondary)
                        }
                    }
                }
                .tint(.primary)
            }
        } header: {
            header(Text("Your Library", tableName: "Search", comment: "Search results: the person's projects")) {
                if layout.librarySeeAll {
                    Button { router.showLibrary(.all) } label: { SeeAllLabel() }
                }
            }
        }
    }

    private func sourceSection(_ section: SearchResultsLayout.SourceSection) -> some View {
        Section {
            ForEach(section.items) { item in
                NavigationLink(value: CatalogRoute.item(item)) {
                    MediaRow(Text(verbatim: item.title), subtitle: rowLine(item).map { Text(verbatim: $0) }, chips: fitChips(item)) {
                        CatalogArtwork(item: item, model: model, aspect: 1)
                    }
                }
                .accessibilityIdentifier("search.result.\(item.id.source.rawValue).\(item.id.key)")
            }
            if let error = section.error { failureRow(error, source: section.source) }
        } header: {
            header(Text(verbatim: section.source.name)) {
                if section.seeAll {
                    NavigationLink(value: CatalogRoute.list(title: section.source.name, source: section.id, query: CatalogQuery(text: query))) {
                        SeeAllLabel()
                    }
                    .accessibilityIdentifier("search.see-all.\(section.id.rawValue)")
                }
            }
        } footer: {
            if let attribution = section.source.attribution { Text(verbatim: attribution) }
        }
    }

    private func failureRow(_ error: CatalogError, source: CatalogSource) -> some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            Label {
                Text(verbatim: error.explained(source: source.name))
            } icon: {
                Image(systemName: "exclamationmark.icloud")
            }
            .foregroundStyle(.secondary)
            if error.offersSignIn {
                Button {
                    sourcesRequest.open()
                } label: {
                    Text("Sign In", tableName: "Search", comment: "A failed source: signs in to the site again")
                }
                .actionButton(.secondary)
                .accessibilityLabel(Text("Sign in to \(source.name)", tableName: "Search", comment: "VoiceOver: a failed source's Sign In; the site's name"))
            } else {
                Button {
                    Task { await retry(source) }
                } label: {
                    Label {
                        Text("Try Again", tableName: "Search", comment: "A failed source: asks it again")
                    } icon: {
                        if retrying.contains(source.id) { ProgressView() } else { Image(systemName: "arrow.clockwise") }
                    }
                }
                .actionButton(.secondary)
                .disabled(retrying.contains(source.id))
            }
        }
        .padding(.vertical, Tokens.Spacing.xs)
        .accessibilityIdentifier("search.failed.\(source.id.rawValue)")
    }

    private func printerSection(_ layout: SearchResultsLayout, printer: SearchBrowseState.Printer) -> some View {
        Section {
            ForEach(layout.printerFiles) { PrinterFileRowView(file: $0) }
        } header: {
            header(Text("Printer Files", tableName: "Search", comment: "Search results: files on the printer")) {
                if layout.printerSeeAll {
                    NavigationLink(value: SearchRoute.printerFiles(matching: query)) { SeeAllLabel() }
                }
            }
        } footer: {
            Text("On \(printer.name)", tableName: "Search", comment: "Search results: whose files; the printer's name")
        }
    }

    /// A section's title with See All at its trailing end, as News' results have it.
    private func header(_ title: Text, @ViewBuilder trailing: () -> some View) -> some View {
        HStack(alignment: .firstTextBaseline) {
            title
            Spacer()
            trailing()
                .font(.subheadline)
                .textCase(nil)
        }
    }

    // MARK: Rows

    /// "creator · source" under the top result.
    private func topLine(_ item: CatalogItem) -> String {
        [item.creator?.name, model.source(item.source)?.name].compactMap { $0 }.joined(separator: " · ")
    }

    /// "creator · license"; Thingiverse's listings carry no license, which the model page reads.
    private func rowLine(_ item: CatalogItem) -> String? {
        let license: String? = item.license.isPublicDomain
            ? String(localized: "Public Domain", table: "Search", comment: "A result's line: the license")
            : item.license.isKnown || item.license.name != CatalogLicense.unknown.name ? item.license.name : nil
        let line = [item.creator?.name, license].compactMap { $0 }.joined(separator: " · ")
        return line.isEmpty ? nil : line
    }

    /// Whether the model fits the selected printer, in a word and a symbol (never color alone).
    private func fitChips(_ item: CatalogItem) -> [RowChip] {
        let fit = ModelFit(size: item.printSize, bed: model.bed)
        guard let value = fit.value else { return [] }
        return [RowChip(id: "fit", title: Text(verbatim: value), systemImage: fit.systemImage)]
    }

    /// Three rows laid out with sample words, redacted, while the first answers come (UI-47).
    private var placeholder: some View {
        List {
            Section {
                ForEach(0..<3, id: \.self) { _ in
                    MediaRow(Text(verbatim: "A model's name"), subtitle: Text(verbatim: "Its creator · CC BY 4.0")) {
                        Rectangle().fill(.fill.tertiary)
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .redacted(reason: .placeholder)
        .accessibilityLabel(Text("Searching…", tableName: "Search", comment: "VoiceOver: results are loading"))
    }

    // MARK: Searching

    private func search() async {
        if let found, found.query == query, scope == .all {
            groups = found.groups
            asked = []
            finished = true
            return
        }
        groups = []
        finished = false
        asked = []
        guard !query.isEmpty else { return }
        // Wait for typing to pause before asking every source.
        try? await Task.sleep(for: .milliseconds(250))
        guard !Task.isCancelled else { return }
        var search = model.catalog.search
        search.providers = search.providers.filter { scope.includes($0.source) }
        asked = search.providers.map(\.source)
        for await group in search.stream(CatalogQuery(text: query, pageSize: SearchResultsLayout.perSource + 1)) {
            guard !Task.isCancelled else { return }
            groups.append(group)
        }
        guard !Task.isCancelled else { return }
        finished = true
    }

    /// Asks one failed source again, and puts its answer in its place.
    private func retry(_ source: CatalogSource) async {
        guard let provider = model.catalog.provider(for: source.id) else { return }
        retrying.insert(source.id)
        defer { retrying.remove(source.id) }
        var search = model.catalog.search
        search.providers = [provider]
        for await group in search.stream(CatalogQuery(text: query, pageSize: SearchResultsLayout.perSource + 1)) {
            if let index = groups.firstIndex(where: { $0.id == group.id }) { groups[index] = group } else { groups.append(group) }
        }
    }

    private func loadPrinterFiles() async {
        guard let printer = state.printer, let files = printer.files, printerFiles?.printer != printer.name else { return }
        if let list = try? await files() { printerFiles = (printer.name, list) }
    }

    private struct SearchKey: Hashable {
        var text: String
        var scope: SearchScope
    }
}
