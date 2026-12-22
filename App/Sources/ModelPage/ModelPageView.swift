// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import ForgeUI
import SwiftUI

/// A model's page (forge D-33; `scene.model-page`), shared by Discover, Search and Library: its
/// pictures full bleed under the bar, the name and who made it, Print… and Download, the facts
/// and fit, an Original's sizes, the description, the license, printing notes, files and links.
/// The name moves into the bar as it scrolls under it, and a compact Print… joins the bar once
/// the big one has scrolled away, as App Store's product page does.
struct ModelPageView: View {
    private struct ViewerTarget: Identifiable {
        /// A file from the Files card, or nil for the model as a whole.
        var file: CatalogFile?
        var id: String { file?.url.absoluteString ?? "model" }
        var zoomID: AnyHashable { file.map { AnyHashable($0.url) } ?? AnyHashable(ModelViewerCoverView.zoomID) }
    }

    private enum Listing { case complete, reading, failed }

    let discover: DiscoverModel
    let projects: ProjectsStore
    let sites: DiscoverSites
    /// The listing as search or a shelf had it; another site's model is then read in full (its
    /// files and license often aren't in the listing).
    @State private var route: ModelPageRoute
    @State private var work = ModelPageWork()
    @State private var opener = LibraryOpener()
    @State private var listing = Listing.complete
    @State private var readAttempt = 0
    @State private var failedImages: Set<URL> = []
    @State private var showsTitle = false
    @State private var printVisible = true
    @State private var viewer: ViewerTarget?
    @State private var printAfterViewer: ViewerTarget?
    @Namespace private var zoom
    @Environment(\.openWorkspace) private var openWorkspace
    @Environment(\.openURL) private var openURL
    @Environment(\.dismiss) private var dismiss
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.forgeMotion) private var motion

    init(route: ModelPageRoute, discover: DiscoverModel, projects: ProjectsStore, sites: DiscoverSites) {
        self.discover = discover
        self.projects = projects
        self.sites = sites
        _route = State(initialValue: route)
    }

    private var subject: ModelPageSubject {
        switch route {
        case .catalog(let item): ModelPageSubject(item: item, source: discover.source(item.source), builtSize: work.builtSize)
        case .file(let file): ModelPageSubject(file: file, location: projects.folder(of: file.url)?.placeAndName)
        }
    }

    /// The pictures' share of the height: less on an iPad, where the page is wide.
    private var mediaShare: Double { sizeClass == .regular ? 0.4 : 0.55 }

    var body: some View {
        let subject = subject
        let pages = ModelMedia.items(for: subject, deviceRender: work.hasDeviceRender(subject), loadsImages: discover.loadsImages,
                                     failed: failedImages)
        let showsArt = pages.first?.rung == .art
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ModelMediaView(pages: pages, title: subject.title, work: work, share: mediaShare, zoom: zoom,
                               viewIn3D: canView(subject) && !showsArt ? { viewer = ViewerTarget() } : nil,
                               failed: { failedImages.insert($0) })
                VStack(alignment: .leading, spacing: Tokens.Spacing.xl) {
                    titles(subject, viewsHere: canView(subject) && showsArt)
                    ModelPageActionsView(subject: subject, work: work, canBuild: canBuild, print: { print(nil) },
                                         download: download, printVisible: { visible in
                                             withAnimation(motion.resolve(.forge())) { printVisible = visible }
                                         })
                    if listing == .failed { listingFailed(subject) }
                    ModelFactsView(subject: subject, fit: ModelFit(size: subject.size, bed: subject.item == nil ? nil : discover.bed))
                    if let item = subject.item { details(item, subject: subject) }
                }
                .padding(Tokens.Spacing.l)
                .padding(.bottom, Tokens.Spacing.xxxl * 2)
                .frame(maxWidth: Tokens.Layout.Width.medium)
                .frame(maxWidth: .infinity)
            }
        }
        .ignoresSafeArea(edges: .top)
        .scrollEdgeEffectStyle(.soft, for: .top)
        .onScrollGeometryChange(for: Bool.self) { geometry in
            geometry.contentOffset.y > geometry.containerSize.height * mediaShare - Tokens.Size.hitTarget * 2
        } action: { _, past in
            withAnimation(motion.resolve(.forge())) { showsTitle = past }
        }
        .background(Backdrop.groupedBackground)
        .navigationTitle(subject.title)
        .toolbarTitleDisplayMode(.inline)
        .toolbar { toolbar(subject) }
        .fullScreenCover(item: $viewer, onDismiss: printAfterLooking) { target in
            cover(target)
                .zoomTransition(from: target.zoomID, in: zoom)
        }
        .alert(isPresented: $work.showsProblem, error: work.problem) { _ in
            Button(String(localized: "OK", table: "Discover", comment: "Model page: closes the alert"), role: .cancel) {}
        } message: { problem in
            Text(problem.failureReason ?? "")
        }
        .libraryOpening(opener)
        .onAppear {
            if work.values.isEmpty, let original = subject.item.flatMap(BuiltOriginal.init) { work.values = original.presetSizes }
        }
        .task(id: "\(subject.key)#\(readAttempt)") { await readListing() }
        .task(id: "\(subject.key)|\(work.values)|\(work.downloads.count)|\(colorScheme)") {
            let location = subject.file.map { projects.location(of: $0.url) }
            await work.renderOnDevice(subject, location: location, dark: colorScheme == .dark)
        }
    }

    // MARK: Parts

    private func titles(_ subject: ModelPageSubject, viewsHere: Bool) -> some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
            Text(subject.title)
                .font(.largeTitle.bold())
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("model.title")
            if let creator = subject.creator {
                Text("by \(creator.name)", tableName: "Discover", comment: "Model page: under the name; the creator")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Group {
                if let source = subject.source {
                    Text("From \(source.name)", tableName: "Discover", comment: "Model page: where the model comes from; a source's name")
                    if subject.flags.contains(.staffPick) {
                        Label(String(localized: "Picked by \(source.name)", table: "Discover", comment: "Model page: a source's pick; its name"),
                              systemImage: "star")
                    }
                }
                if subject.flags.contains(.aiGenerated) {
                    Label(subject.source.map {
                        String(localized: "Made with AI, says \($0.name)", table: "Discover", comment: "Model page: an AI-made model; the source's name")
                    } ?? String(localized: "Made with AI", table: "Discover", comment: "Model page: an AI-made model"),
                          systemImage: "sparkles")
                }
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
            if viewsHere {
                // With no picture to float over, View in 3D sits under the name (decision 3).
                Button { viewer = ViewerTarget() } label: {
                    Label(String(localized: "View in 3D", table: "Discover", comment: "Model page: opens the 3D viewer"), systemImage: "rotate.3d")
                }
                .actionButton(.secondary)
                .zoomSource(id: ModelViewerCoverView.zoomID, in: zoom)
                .padding(.top, Tokens.Spacing.s)
                .accessibilityIdentifier("model.view-3d")
            }
        }
    }

    private func listingFailed(_ subject: ModelPageSubject) -> some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            Text("Couldn't read everything from \(subject.source?.name ?? "").", tableName: "Discover",
                 comment: "Model page: the full listing didn't load; the site's name")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Button(String(localized: "Try Again", table: "Discover", comment: "Model page: reads the full listing again")) { readAttempt += 1 }
                .actionButton(.secondary)
        }
    }

    @ViewBuilder private func details(_ item: CatalogItem, subject: ModelPageSubject) -> some View {
        if let original = BuiltOriginal(item) { ModelSizesView(original: original, work: work) }
        if let summary = item.summary {
            ExpandableText(Text(summary), lineLimit: 3, more: Text("More", tableName: "Discover", comment: "Model page: expands collapsed text"))
                .accessibilityIdentifier("model.description")
        }
        ModelLicenseCardView(license: item.license)
            .redacted(reason: listing == .reading ? .placeholder : [])
        ModelNotesView(item: item)
        if subject.listsFiles {
            ModelFilesCardView(item: item, loadsImages: discover.loadsImages, working: printingFile, isWorking: work.isWorking,
                               zoom: zoom, view: { viewer = ViewerTarget(file: $0) }, print: { print($0) })
                .redacted(reason: listing == .reading ? .placeholder : [])
        }
        ModelLinksCardView(subject: subject)
    }

    @ToolbarContentBuilder private func toolbar(_ subject: ModelPageSubject) -> some ToolbarContent {
        ToolbarItem(placement: .title) {
            Text(subject.title)
                .font(.headline)
                .lineLimit(1)
                .opacity(showsTitle ? 1 : 0)
                .accessibilityHidden(!showsTitle)
        }
        ToolbarItemGroup(placement: .primaryAction) {
            if let item = subject.item, !typeSize.isAccessibilitySize { saveButton(item) }
            if let page = subject.webPage {
                ShareLink(item: page)
            } else if let file = subject.file {
                ShareLink(item: file.url)
            }
        }
        if showsCompactPrint(subject) {
            ToolbarSpacer(.fixed, placement: .primaryAction)
            ToolbarItem(placement: .primaryAction) {
                Button {
                    print(nil)
                } label: {
                    Text(String(localized: "Print…", table: "Discover", comment: "Model page: puts the model on the plate"))
                }
                .buttonStyle(.glassProminent)
                .disabled(work.isWorking || !canBuild)
                .accessibilityIdentifier("model.print-compact")
            }
        }
        if let item = subject.item, typeSize.isAccessibilitySize || subject.isSite {
            ToolbarItemGroup(placement: .secondaryAction) {
                if typeSize.isAccessibilitySize { saveButton(item) }
                if let source = subject.source, subject.isSite { siteActions(item, source: source) }
            }
        }
    }

    private func saveButton(_ item: CatalogItem) -> some View {
        let saved = discover.isSaved(item)
        return Button {
            Task { await discover.toggleSaved(item) }
        } label: {
            Label(saved ? String(localized: "Saved", table: "Discover", comment: "Model page: Save, once saved")
                  : String(localized: "Save", table: "Discover", comment: "Model page: keeps the model in Saved"),
                  systemImage: saved ? "bookmark.fill" : "bookmark")
        }
        .accessibilityIdentifier("model.save")
    }

    /// Another site's model (forge `docs/content-policy.md`): reports go to the site, where its
    /// own Report button is; hiding is on this device, and closes the page.
    @ViewBuilder private func siteActions(_ item: CatalogItem, source: CatalogSource) -> some View {
        if let page = item.pageURL {
            Button {
                openURL(page)
            } label: {
                Label(String(localized: "Report on \(source.name)…", table: "Discover", comment: "Model page: reports the model on its site"),
                      systemImage: "flag")
            }
        }
        Button {
            sites.hide(item)
            dismiss()
        } label: {
            Label(String(localized: "Hide This Model", table: "Discover", comment: "Model page: hides a site's model on this device"),
                  systemImage: "eye.slash")
        }
        if let creator = item.creator {
            Button {
                sites.hideCreator(of: item, sourceName: source.name)
                dismiss()
            } label: {
                Label(String(localized: "Hide Models by \(creator.name)", table: "Discover",
                             comment: "Model page: hides a creator's models on this device; the creator's name"),
                      systemImage: "person.crop.circle.badge.xmark")
            }
        }
    }

    @ViewBuilder private func cover(_ target: ViewerTarget) -> some View {
        switch route {
        case .catalog(let item):
            ModelViewerCoverView(title: item.title,
                                 load: { try await work.viewerModel(target.file, of: item, catalog: discover.catalog) },
                                 print: { printAfterViewer = target })
        case .file(let file):
            ModelViewerCoverView(file: file, projects: projects, print: { printAfterViewer = target })
        }
    }

    // MARK: State

    /// An Original whose sizes have problems can't be built.
    private var canBuild: Bool {
        guard let original = subject.item.flatMap(BuiltOriginal.init) else { return true }
        return !original.findings(work.values).contains(where: \.isError)
    }

    private var printingFile: URL? {
        if case .printing(let file) = work.working { return file }
        return nil
    }

    /// Whether there's a model to look at: a Library model, an Original, or a model with files.
    private func canView(_ subject: ModelPageSubject) -> Bool {
        if let file = subject.file { return file.kind == .model }
        return subject.item.map { $0.access != .link } ?? false
    }

    private func showsCompactPrint(_ subject: ModelPageSubject) -> Bool {
        guard !printVisible else { return false }
        if subject.file != nil { return true }
        return subject.item.map { $0.access != .link } ?? false
    }

    // MARK: Actions

    /// Print…: `file`, or the model's first file; a Library file opens as Library opens it.
    private func print(_ file: CatalogFile?) {
        switch route {
        case .catalog(let item):
            Task { await work.open(file ?? item.files.first, of: item, catalog: discover.catalog, workspace: openWorkspace) }
        case .file(let file):
            opener.open(file, store: projects, workspace: openWorkspace)
        }
    }

    private func download() {
        guard case .catalog(let item) = route else { return }
        Task { await work.addToProjects(item, catalog: discover.catalog) }
    }

    /// Print… from the viewer, once its cover has gone, so the plate isn't presented over it.
    private func printAfterLooking() {
        guard let target = printAfterViewer else { return }
        printAfterViewer = nil
        print(target.file)
    }

    /// Another site's model, read in full; the listing stays if that fails.
    private func readListing() async {
        guard case .catalog(let item) = route, discover.source(item.source)?.kind == .site else { return }
        listing = .reading
        do {
            let full = try await discover.catalog.item(item.id)
            route = .catalog(full)
            listing = .complete
        } catch is CancellationError {
            listing = .complete
        } catch {
            listing = .failed
        }
    }
}
