// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// Scenes 1–5: the printer dashboard, Library, Discover, the model page, and adding a printer.
/// The first four run inside Thingforge's tabs (`SceneShell`), sharing one live print.
enum PrinterAndLibraryScenes {
    static let all: [GalleryEntry] = [printerDashboard, library, discover, modelPage, addPrinter]

    static let printerDashboard = GalleryEntry(
        id: "scene.printer-dashboard", name: "Printer Dashboard",
        summary: "A printer in its own colors: the live print, its temperatures and camera, and the print in the accessory on every other tab.",
        group: .statusAndData, layer: .scene, status: .settled,
        rules: [3, 4, 6, 7, 9, 21, 23, 32, 34, 39, 42, 43, 44],
        builtFrom: ["StatusHero", "MetricChip", "TemperatureChart", "CameraTile", "IdentityHeroHeader", "Button(role: .destructive)", ".confirmationDialog",
                    "AccessoryStatus", ".statusAccessory", ".toolbarTitleMenu", "ToolbarItem(placement: .subtitle)", "GlassMediaLiveView",
                    ".zoomSource / .zoomTransition", "TabView", "LivePrintSession"],
        usedIn: ["Printer tab", "Every other tab, through the accessory"],
        whenToUse: "Watching a printer: switch printers from the title, read the print at a glance, pause it, stop it once you confirm, and open the camera. On the other tabs the print rides in the tab bar's accessory, which zooms open into the live camera.",
        whenNotToUse: "Setting a printer up (a sheet, rule 8) or a print's history (Library's Prints). Never start a print from here without the preflight (D-17).",
        motion: "Progress, temperatures and time left roll in place once a second; the temperature lines drift in from the trailing edge. After a minute the print finishes: the ring fills, the state's symbol draws its check, and the success haptic plays, here or from the accessory. The camera zooms out of its tile. With Reduce Motion the values hold still and pages fade.",
        snippet: """
        TabView { … Tab("Printer") { PrinterDashboardPage(…) } }
            .statusAccessory(isEnabled: tab != .printer) {
                AccessoryStatus(systemImage: "printer.fill", title: Text(printer.name), detail: Text("42% · 1 h 12 min"))
            }
        StatusHero(state: .printing, title: Text("tower.3mf"), progress: 0.42, timeLeft: Text("1 h 12 min left")) {
            MetricChip(Text("Nozzle"), value: Text("215"), unit: Text("°C"), systemImage: "flame.fill")
        } actions: {
            Button("Pause", systemImage: "pause.fill") { … }.actionButton(.primary)
            Button("Stop Print", systemImage: "stop.fill", role: .destructive) { confirmsStop = true }
                .actionButton(.secondary)
                .confirmationDialog("Stop the print?", isPresented: $confirmsStop, titleVisibility: .visible) {
                    Button("Stop Print", role: .destructive) { … }
                }
        }
        TemperatureChart([nozzle, bed])
        """,
        stage: .screen, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        SceneShell(context: context, tab: .printer)
    }

    static let library = GalleryEntry(
        id: "scene.library", name: "Library",
        summary: "Everything kept, as the collection browser: All · Models · Prints · Captures, search and View, grid and list, select and delete.",
        group: .collectionsAndCards, layer: .scene, status: .needsReview,
        rules: [3, 9, 11, 12, 19, 21, 22, 33, 42, 44],
        builtFrom: ["CollectionBrowser", "HorizontalMenu", "CollectionViewMenu", ".selectMode", "FilteredEmptyState", "ModelCard",
                    "MediaCard", "MediaRow", ".stickyBar", ".searchable", ".contextMenu(menuItems:preview:)", "ShareLink",
                    ".confirmationDialog", "NavigationLink(value:)", ".zoomTransition", "TabView"],
        usedIn: ["Library tab"],
        whenToUse: "Everything Thingforge keeps, in one browsable place: the horizontal menu switches what kind, search and the View menu narrow and sort, and Select acts on several at once.",
        whenNotToUse: "A sample of the library on a mixed page (shelves), or a project's own files (Projects, which never moves or renames them, D-12).",
        motion: "Switching kind or sort reflows the grid; select mode slides the bottom bar up as the tab bar steps aside; touch and hold lifts a card into its preview; a card zooms into its page. With Reduce Motion the grid changes at once.",
        snippet: """
        CollectionBrowser(items, layout: layout, selection: $selection, isSelecting: isSelecting, zoom: zoom,
                          route: { $0 }) { card($0) } row: { row($0) } menu: { menu($0) } preview: { … }
            .stickyBar { HorizontalMenu(selection: $kind) { kinds } }
            .selectMode($isSelecting, selected: selection.count, total: items.count, title: Text("Library"), …) {
                ShareLink(item: names) { … }
                Button("Delete", systemImage: "trash", role: .destructive) { confirmsDelete = true }
            }
            .navigationDestination(for: LibraryItem.self) { SceneModelPage(model: $0.model).zoomTransition(from: $0.id, in: zoom) }
        """,
        stage: .screen, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        SceneShell(context: context, tab: .library)
    }

    static let discover = GalleryEntry(
        id: "scene.discover", name: "Discover",
        summary: "A hero carousel, shelves with See All, the week's top prints as ranked rows, and stories that zoom into a model's page.",
        group: .collectionsAndCards, layer: .scene, status: .needsReview,
        rules: [3, 9, 10, 22, 33, 35, 38, 39, 43, 44],
        builtFrom: ["Shelf", "ShelfSection", "EditorialCard", "ModelCard", "RankedRow", "CardLink", "SectionTitleLink",
                    ".zoomTransition", "NavigationStack(path:)", "TabView", "ContentUnavailableView"],
        usedIn: ["Discover tab"],
        whenToUse: "Browsing what's new across the catalogs people follow: a few big stories that page one at a time, shelves that sample a collection with See All for the rest, a ranking, and stories. Every card opens its model's page by zooming out of itself.",
        whenNotToUse: "Searching (the Search tab) or a whole collection (See All opens the grid). Offline, Discover says so and points to what still works (D-24).",
        motion: "The hero pages one story at a time; shelf cards shrink and fade a little as they leave; a card zooms into its page and back into its place. With Reduce Motion cards only fade and pages cross-fade.",
        snippet: """
        Shelf(stories, columns: 1, peeks: true, paging: .byOne) { story in
            CardLink(value: Route.model(story.model), zoomIn: zoom) { EditorialCard(…) { art } }
                .cardSize(.fullBleed)
        }
        ShelfSection(Text("New This Week"), count: models.count, models, peeks: true, seeAll: { … }) { model in
            CardLink(value: Route.model(model.id), zoomIn: zoom) { ModelCard(…) }
        }
        """,
        stage: .screen, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        SceneShell(context: context, tab: .discover)
    }

    static let modelPage = GalleryEntry(
        id: "scene.model-page", name: "Model Page",
        summary: "Pictures full bleed under floating glass, Open on the Plate and Add to Library first, facts, license, a description with More, files.",
        group: .glassAndOverlays, layer: .scene, status: .needsReview,
        rules: [7, 10, 23, 24, 33, 35, 39, 42, 43, 44],
        builtFrom: ["ExpandableText", "MetricChip", "CardMarks", "IconTileRow", "MediaScrim", ".buttonStyle(.glass)",
                    "GlassEffectContainer", "TabView(.page)", ".scrollEdgeEffectStyle(.soft, for: .top)",
                    ".onScrollGeometryChange", "ToolbarItem(placement: .title)", ".actionButton(_:fillsWidth:)", "Link",
                    ".fullScreenCover(isPresented:)", ".zoomSource / .zoomTransition"],
        usedIn: ["Discover", "Library", "Search"],
        whenToUse: "A model's own page, opened from any card: its pictures first, then what you'd do with it, then what you'd want to know before printing it. Open on the Plate opens the plate editor as a full-screen cover, never a push (rule 7).",
        whenNotToUse: "Editing the model (the plate) or a print's record (Library's Prints). Never put the license below the fold of the files: it decides whether the model may be remixed (D-33).",
        motion: "The page zooms out of the card that opened it. Pictures page sideways; Like swaps its symbol with a tap of haptics; More opens the description in place. As the name scrolls under the bar it fades into the bar, and the bar's soft edge effect blurs what's under it. Open on the Plate zooms the editor out of the button over the tab bar, and its X shrinks it back. With Reduce Motion the description and title change at once, and the zoom becomes a cross-fade.",
        snippet: """
        ScrollView { media; titles; actions; MetricStrip { MetricChip(…) }; license
                     ExpandableText(Text(description), lineLimit: 3, more: Text("More")); files }
            .ignoresSafeArea(edges: .top)
            .scrollEdgeEffectStyle(.soft, for: .top)
            .toolbar { ToolbarItem(placement: .title) { Text(name).opacity(showsTitle ? 1 : 0) } }
        """,
        stage: .screen, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        SceneShell(context: context, tab: .discover, openModel: Samples.models[0].id)
    }

    static let addPrinter = GalleryEntry(
        id: "scene.add-printer", name: "Add a Printer",
        summary: "The nested-presentations pattern end to end: a task sheet that finds printers, a pushed connection step, menus, and the check.",
        group: .presentations, layer: .scene, status: .settled,
        rules: [8, 10, 15, 16, 17, 18, 20, 21, 25, 26, 32, 43],
        builtFrom: ["TaskSheet", "IconTileRow", "StatusRow", "IdentityBadge", "IdentityDot", "NavigationLink(value:)",
                    ".navigationDestination(for:)", "Picker(.menu)", "Picker(selection:content:label:currentValueLabel:)", "SecureField",
                    ".confirmationDialog", ".dismissalConfirmationDialog", "ToolbarItem(placement: .confirmationAction)",
                    ".zoomSource / .zoomTransition"],
        usedIn: ["Printer tab", "First run, when a printer is first needed (D-36)"],
        whenToUse: "Adding a printer: the sheet looks on the network as it opens and lists what answers; choosing one, typing an address or picking Export Only pushes the connection step. The check stays gray until the name and address are there; closing with anything filled in asks first.",
        whenNotToUse: "Editing a printer that's already added (its settings sheet), or a second sheet over this one: steps push inside it (rule 15).",
        motion: "The sheet grows out of +. Printers slide in from the top of their section as they answer. Steps push from the trailing edge; menus grow from their rows; the discard dialog grows from the X. With Reduce Motion printers appear and steps cross-fade.",
        snippet: """
        .sheet(isPresented: $adds) {
            TaskSheet(title: Text("Add Printer"), isValid: draft.isValid, hasChanges: changed, discardWords: words, onConfirm: add) {
                Form {
                    Section("On This Network") { ForEach(found) { NavigationLink(value: ConnectionRoute.found($0.id)) { IconTileRow(…) } } }
                }
                .navigationDestination(for: ConnectionRoute.self) { ConnectionStep(draft: $draft, source: $0) }
            }
        }
        """,
        stage: .screen, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        AddPrinterPage(context: context)
    }
}
