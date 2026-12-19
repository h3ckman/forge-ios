// SPDX-License-Identifier: AGPL-3.0-only
#if DEBUG
import CatalogKit
import CatalogKitApple
import ForgeUI
import PrinterKit
import SwiftUI

// Search's landing and results at every layout class, compact height and an accessibility size:
// signed in, with the sign-in card, with no printer; results streaming, with a failed site, with
// nothing found, and with a scope picked.

enum SearchPreviewState {
    case signedIn, signInCard, noPrinter, streaming, failedSite, noResults

    @MainActor var model: DiscoverModel {
        let sites: [any CatalogProvider] = switch self {
        case .signedIn, .noPrinter, .noResults: [DiscoverPreviewSite("MyMiniFactory")]
        case .signInCard: []
        case .streaming: [DiscoverPreviewSite("MyMiniFactory"), DiscoverPreviewSite("Thingiverse", .hangs)]
        case .failedSite: [DiscoverPreviewSite("MyMiniFactory"), DiscoverPreviewSite("Thingiverse", .fails(.needsSignIn))]
        }
        let model = DiscoverModel(savedFile: nil, projects: { [] }, sites: sites, offeredSites: ["MyMiniFactory", "Thingiverse"])
        model.loadsImages = false
        model.bedOverride = ("Ender 3 Pro", Dimensions(x: 220, y: 220, z: 250))
        return model
    }

    var browseState: SearchBrowseState {
        let printer = SearchBrowseState.Printer(name: "Ender 3 Pro", capabilities: [.fileUploading, .macroRunning, .jobHistory],
                                                files: { [RemoteFile(path: "Calibration Cube.gcode", size: 310_000),
                                                          RemoteFile(path: "Cube Stand.gcode", size: 820_000)] })
        return SearchBrowseState(
            sites: [.init(id: "myminifactory", name: "MyMiniFactory", signedIn: self != .signInCard),
                    .init(id: "thingiverse", name: "Thingiverse", signedIn: self == .failedSite || self == .streaming)],
            library: LibraryCounts(models: 12, prints: 31, captures: 4, folders: 1),
            printer: self == .noPrinter ? nil : printer)
    }

    var text: String {
        switch self {
        case .signedIn, .signInCard, .noPrinter: ""
        case .streaming, .failedSite: "Stand"
        case .noResults: "zzyzx"
        }
    }
}

/// The rebuilt Search in its own stack, at a layout class.
struct SearchPreview: View {
    let state: SearchPreviewState
    let layout: WorkspaceLayout
    let compactHeight: Bool
    var scope: SearchScope?
    @State private var text: String
    @State private var model: DiscoverModel
    @State private var sites = DiscoverSites(config: CatalogSiteConfig(), tokens: MemorySiteTokenStore(),
                                             defaults: UserDefaults(suiteName: "search-preview") ?? .standard)
    @State private var request = DiscoverSourcesRequest()
    @State private var router = AppRouter()

    init(_ state: SearchPreviewState, _ layout: WorkspaceLayout = .compact, compactHeight: Bool = false, scope: SearchScope? = nil) {
        self.state = state
        self.layout = layout
        self.compactHeight = compactHeight
        self.scope = scope
        _text = State(initialValue: state.text)
        _model = State(initialValue: state.model)
    }

    var body: some View {
        NavigationStack {
            Group {
                if let scope {
                    SearchResultsView(query: "Stand", scope: scope, model: model, projects: .shared, state: state.browseState,
                                      sourcesRequest: request)
                } else {
                    SearchPageView(text: $text, model: model, router: router, sites: sites, sourcesRequest: request, projects: .shared,
                                   printers: .shared, browseState: state.browseState)
                }
            }
            .navigationTitle(Text(verbatim: "Search"))
        }
        // The tab view's field at compact width, as `RootView` gives it.
        .modifier(AppSearchField(place: .tabView, text: $text, prompt: Text(verbatim: "Models, Library, Printer and Help")))
        .task { await model.load() }
        .environment(router)
        .environment(\.workspaceLayout, layout)
        .environment(\.horizontalSizeClass, layout == .compact ? .compact : .regular)
        .environment(\.verticalSizeClass, compactHeight ? .compact : .regular)
    }
}

#Preview("Landing · signed in · compact") { SearchPreview(.signedIn) }
#Preview("Landing · signed in · expanded") { SearchPreview(.signedIn, .expanded) }
#Preview("Landing · signed in · compact height") { SearchPreview(.signedIn, .medium, compactHeight: true) }
#Preview("Landing · signed in · AX5") { SearchPreview(.signedIn).dynamicTypeSize(.accessibility5) }
#Preview("Landing · sign-in card") { SearchPreview(.signInCard) }
#Preview("Landing · no printer") { SearchPreview(.noPrinter) }
#Preview("Results · streaming · compact") { SearchPreview(.streaming) }
#Preview("Results · streaming · expanded") { SearchPreview(.streaming, .expanded) }
#Preview("Results · streaming · AX5") { SearchPreview(.streaming).dynamicTypeSize(.accessibility5) }
#Preview("Results · a failed site") { SearchPreview(.failedSite) }
#Preview("Results · a failed site · compact height") { SearchPreview(.failedSite, .medium, compactHeight: true) }
#Preview("Results · nothing found") { SearchPreview(.noResults) }
#Preview("Results · scope Thingforge") { SearchPreview(.signedIn, scope: .thingforge) }
#endif
