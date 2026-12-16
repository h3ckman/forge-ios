// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

// The presentation motion patterns (00-phase-0 › Motion, "What we add"): chip selection, tile
// to page and button to sheet. Each shows its recipe under the stage: the native parts, the
// timing token, the haptic and the Reduce Motion version.

extension FlowPatternEntries {
    static let chipSelection = GalleryEntry(
        id: "kit.chip-selection", name: "Chip Selection",
        summary: "The highlight slides between chips, and the page below cross-fades.",
        group: .navigation, layer: .pattern, status: .needsReview,
        variants: [
            Variant("chips", "Chips", note: "One highlight slides from chip to chip; the shelf below cross-fades."),
            Variant("tabs", "Tabs Picker", note: "iOS's own tabs: the native choice when the options fit."),
            Variant("filters", "Filter Chips", note: "Each chosen chip pops its check; the rows leave and arrive in place."),
        ],
        states: [.full, .loading],
        controls: [.textLength, .count("chips", "Chips", 2...5, initial: 4), .toggle("recipe", "Show the recipe", true)],
        rules: [38, 39, 40, 42, 43],
        builtFrom: ["HorizontalMenu", "matchedGeometryEffect", ".crossFades(on:)", ".tabsPickerStyle()",
                    ".sensoryFeedback(.selection)", ".contentTransition(.numericText)", ".paced", ".printingPlaceholder"],
        usedIn: ["Library shelves", "Discover sources", "Printer history", "Gallery: entry page (variants)"],
        whenToUse: """
            Whenever a chip or tab changes what the page shows: the highlight says which one is chosen by moving \
            there, and the page cross-fades so nothing jumps. Filters toggle in place, so the rows that stay keep \
            their place and the ones that go fade out.
            """,
        whenNotToUse: """
            Moving between places (the tab bar's job), or a slide of the whole page sideways: the content changed, \
            it didn't move. Never animate the page on scroll.
            """,
        motion: """
            The chosen chip's capsule slides at the standard token (250 ms, the standard curve) with a selection \
            haptic, and the row scrolls it to the center. The page cross-fades at the same pace. Filter checks pop \
            in at quick (150 ms) and counts roll. With Reduce Motion the highlight and the page change at once, and \
            the haptic stays.
            """,
        snippet: """
            HorizontalMenu(selection: $shelf) {
                ForEach(shelves) { Label($0.title, systemImage: $0.symbol).tag($0.id) }
            }
            ShelfRows(shelf)
                .crossFades(on: shelf)
            """,
        stage: .inline(minHeight: 420), added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        ChipSelectionStage(context: context)
    }

    static let tileToPage = GalleryEntry(
        id: "kit.tile-to-page", name: "Tile to Page",
        summary: "A model or printer card zooms into its page, and Back shrinks it home.",
        group: .collectionsAndCards, layer: .pattern, status: .needsReview,
        variants: [
            Variant("models", "Model Cards", note: "Tap a card: it grows into the model's page. Back, or a swipe down, shrinks it home."),
            Variant("printers", "Printer Cards", note: "Each printer card zooms into its live page."),
            Variant("rows", "List Thumbnails", note: "In a list, the thumbnail is the source: the page grows out of it."),
        ],
        states: [.full, .loading],
        controls: [.textLength, .toggle("zoom", "Zoom from the tile", true), .toggle("recipe", "Show the recipe")],
        rules: [7, 38, 39, 40, 47],
        builtFrom: [".zoomSource(id:in:)", ".zoomTransition(from:in:)", "matchedTransitionSource",
                    ".navigationTransition(.zoom)", "NavigationStack(path:)", "NavigationLink(value:)", "LazyVGrid",
                    ".printingPlaceholder"],
        usedIn: ["Library", "Discover", "Printer tab (several printers)", "Search results"],
        whenToUse: """
            A card or thumbnail that opens the thing it shows: the page grows out of it, so it's clear where it \
            came from and where Back goes. The system's zoom, so the swipe down to close and the interactive \
            shrink come with it.
            """,
        whenNotToUse: """
            Rows that open settings or lists (a plain push), or a tile whose page isn't about the tile. Never a \
            custom hero animation: the zoom is iOS's own.
            """,
        motion: """
            The system's zoom: the card grows into the page, and Back, the edge swipe or a swipe down shrinks it \
            into its place in the grid, interactively. While loading, the cards print in and can't open. With \
            Reduce Motion (or with the switch off) it's the system's push, a cross-fade when the device reduces \
            motion.
            """,
        snippet: """
            NavigationLink(value: model) { ModelCard(model) }
                .zoomSource(id: model.id, in: zoom)
            // …
            .navigationDestination(for: Model.self) { model in
                ModelPage(model).zoomTransition(from: model.id, in: zoom)
            }
            """,
        stage: .screen, backdrop: .plain, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        TileToPageStage(context: context)
    }

    static let buttonToSheet = GalleryEntry(
        id: "kit.button-to-sheet", name: "Button to Sheet",
        summary: "Print, Slice and Add open their sheets by growing out of the button.",
        group: .presentations, layer: .pattern, status: .needsReview,
        variants: [
            Variant("print", "Print", note: "Print… at the bottom grows into the print sheet."),
            Variant("slice", "Slice", note: "The floating Slice button grows into the slice sheet, which slices and shows the result."),
            Variant("add", "Add", note: "The + in the bar grows into Add Printer."),
        ],
        states: [.full],
        controls: [.textLength, .toggle("zoom", "Grow from the button", true), .choice("detent", "Detent", ["Medium", "Large"]),
                   .toggle("recipe", "Show the recipe")],
        rules: [8, 15, 16, 23, 24, 38, 39],
        builtFrom: [".zoomSource(id:in:)", "ToolbarContent.zoomSource(id:in:)", ".zoomTransition(from:in:)", ".sheet",
                    ".presentationDetents", "TaskSheet", "SliceSummary", ".buttonStyle(.glassProminent)"],
        usedIn: ["Model page (Print)", "Plate editor (Slice)", "Printer tab (Add Printer)", "Library (Add)"],
        whenToUse: """
            The main buttons that open a task: the sheet grows out of the button that asked, so the task reads as \
            that button's, and closes back into it.
            """,
        whenNotToUse: """
            Menus (they grow from their trigger on their own, rule 19), alerts, or a sheet nobody asked for, such \
            as What's New. Never a second sheet over a sheet.
            """,
        motion: """
            The system's zoom: the button's shape grows into the sheet at its detent, and swiping down shrinks the \
            sheet back into the button. Slice then fills its progress at the kit's pace and the result rises in. \
            With Reduce Motion (or with the switch off) the sheet rises as usual, and the progress jumps.
            """,
        snippet: """
            Button("Print…", systemImage: "printer") { prints = true }
                .zoomSource(id: "print", in: zoom)
                .sheet(isPresented: $prints) {
                    PrintSheet().zoomTransition(from: "print", in: zoom)
                        .presentationDetents([.medium, .large])
                }
            // in a toolbar:
            ToolbarItem { Button("Add", systemImage: "plus") { adds = true } }
                .zoomSource(id: "add", in: zoom)
            """,
        stage: .screen, backdrop: .plain, branchesAtRegularWidth: true, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        ButtonToSheetStage(context: context)
    }
}

// MARK: - The recipe

/// A motion pattern's recipe: the native parts, its token, its haptic and its Reduce Motion
/// version, as rows. The Reduce Motion row says when it's the one playing.
private struct MotionRecipe: View {
    let context: EntryContext
    let native: String
    let timing: String
    let haptic: String
    let reduced: String
    @Environment(\.forgeMotion) private var motion

    var body: some View {
        row(context.text("Native"), native, systemImage: "apple.logo")
        row(context.text("Timing"), timing, systemImage: "timer")
        row(context.text("Haptic"), haptic, systemImage: "iphone.radiowaves.left.and.right")
        row(context.text(motion.reduced ? "Reduce Motion · playing now" : "Reduce Motion"), reduced,
            systemImage: "figure.walk.motion")
    }

    private func row(_ title: String, _ detail: String, systemImage: String) -> some View {
        Label {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(title)
                    .textRole(.header)
                    .font(.subheadline.weight(.semibold))
                Text(context.text(detail))
                    .textRole(.caption)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } icon: {
            Image(systemName: systemImage).foregroundStyle(.tint)
        }
        .accessibilityElement(children: .combine)
    }
}

/// The recipe as a card, for stages that aren't lists.
private struct MotionRecipeCard: View {
    let recipe: MotionRecipe

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            recipe
        }
        .inCard()
    }
}

// MARK: - Chip selection

private struct Shelf: Identifiable {
    let id: String
    let title: String
    let long: String
    let systemImage: String
    /// Which sample models the shelf shows, by index.
    let models: [Int]

    static let all: [Shelf] = [
        Shelf(id: "recent", title: "Recent", long: "Recently added", systemImage: "clock", models: [0, 1, 2]),
        Shelf(id: "favorites", title: "Favorites", long: "Your favorites", systemImage: "star", models: [3, 5, 7]),
        Shelf(id: "printed", title: "Printed", long: "Printed before", systemImage: "checkmark.seal", models: [4, 0, 6]),
        Shelf(id: "queued", title: "Queued", long: "Waiting to print", systemImage: "tray.full", models: [2, 7]),
        Shelf(id: "scans", title: "Scans", long: "Your own scans", systemImage: "camera.viewfinder", models: [6, 3, 1, 5]),
    ]
}

private struct ChipSelectionStage: View {
    let context: EntryContext
    @State private var shelf = Shelf.all[0].id
    @State private var materials: Set<String> = ["PLA"]

    private var shelves: [Shelf] { Array(Shelf.all.prefix(context.count("chips"))) }
    private var isLoading: Bool { context.state == .loading }

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
            switch context.variant {
            case "tabs":
                Picker(context.text("Shelf"), selection: $shelf) {
                    ForEach(shelves) { Text(context.text($0.title, long: $0.long)).tag($0.id) }
                }
                .tabsPickerStyle()
                .padding(.horizontal, Tokens.Spacing.l)
                .accessibilityIdentifier(context.id("tabs"))
                shelfCard
            case "filters":
                HorizontalMenu(selection: $materials) {
                    materialItems
                } all: {
                    Text(context.text("All"))
                        .menuCount(Samples.models.count)
                        .accessibilityIdentifier(context.id("all"))
                }
                .accessibilityIdentifier(context.id("filters"))
                filteredCard
            default:
                HorizontalMenu(selection: $shelf) {
                    ForEach(shelves) { shelf in
                        Label { Text(context.text(shelf.title, long: shelf.long)) } icon: { Image(systemName: shelf.systemImage) }
                            .tag(shelf.id)
                            .menuCount(shelf.models.count)
                            .accessibilityIdentifier(context.id(shelf.id))
                    }
                }
                .accessibilityIdentifier(context.id("chips"))
                shelfCard
            }
            if context.flag("recipe") {
                MotionRecipeCard(recipe: recipe)
                    .padding(.horizontal, Tokens.Spacing.l)
            }
        }
        .frame(maxWidth: 520)
    }

    private var recipe: MotionRecipe {
        switch context.variant {
        case "tabs":
            MotionRecipe(context: context, native: "Picker with .pickerStyle(.tabs): iOS slides its own highlight.",
                         timing: "The system's; the page below cross-fades at standard (250 ms).",
                         haptic: "The system's selection tick.",
                         reduced: "The system's highlight changes at once; the page swaps in place.")
        case "filters":
            MotionRecipe(context: context, native: "Glass chips in a GlassEffectContainer, each with its own tinted capsule.",
                         timing: "Checks pop in at quick (150 ms); rows fade at standard (250 ms); counts roll.",
                         haptic: "A selection tick on every toggle.",
                         reduced: "Checks and rows appear at once; the counts change in place.")
        default:
            MotionRecipe(context: context, native: "One capsule under the chosen chip, moved with matchedGeometryEffect.",
                         timing: "Standard (250 ms, the standard curve) for the slide and the cross-fade.",
                         haptic: "A selection tick when the chip changes.",
                         reduced: "The highlight jumps and the page swaps at once; the tick stays.")
        }
    }

    private var current: Shelf { shelves.first { $0.id == shelf } ?? shelves[0] }

    private var shelfCard: some View {
        ModelCardList(context: context, models: current.models.map { Samples.models[$0 % Samples.models.count] },
                      isLoading: isLoading)
            .crossFades(on: shelf)
            .padding(.horizontal, Tokens.Spacing.l)
    }

    private static let materialNames = ["PLA", "PETG", "TPU", "PLA Silk"]

    private var materialItems: some View {
        ForEach(Self.materialNames, id: \.self) { name in
            Text(verbatim: name)
                .tag(name)
                .menuCount(Samples.models.filter { $0.material == name }.count)
                .accessibilityIdentifier(context.id(name.lowercased()))
        }
    }

    private var filteredCard: some View {
        let shown = Samples.models.filter { materials.isEmpty || materials.contains($0.material) }
        return Group {
            if shown.isEmpty {
                FilteredEmptyState(title: Text(context.text("No Models Match")), filters: materials.sorted().map { Text(verbatim: $0) },
                                   clearTitle: Text(context.text("Clear Filters"))) { materials.removeAll() }
            } else {
                ModelCardList(context: context, models: shown, isLoading: isLoading)
            }
        }
        .padding(.horizontal, Tokens.Spacing.l)
        .paced(.forge(), value: materials)
    }
}

/// Models as rows in a grouped card; each row fades as it leaves or arrives.
private struct ModelCardList: View {
    let context: EntryContext
    let models: [Samples.Model]
    let isLoading: Bool

    var body: some View {
        VStack(spacing: Tokens.Spacing.m) {
            ForEach(models) { model in
                KitEntries.ModelRow(model: model, context: context)
                    .printingPlaceholder(isLoading: isLoading)
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity)
        .inCard(padding: Tokens.Spacing.m)
    }
}

// MARK: - Tile to page

private struct TileToPageStage: View {
    let context: EntryContext
    @Environment(\.forgeMotion) private var motion
    @Namespace private var zoom
    @State private var path: [TileRoute] = []

    private var zooms: Bool { context.flag("zoom") && !motion.reduced }
    private var isLoading: Bool { context.state == .loading }

    private let columns = [GridItem(.adaptive(minimum: 150), spacing: Tokens.Spacing.m)]

    var body: some View {
        NavigationStack(path: $path) {
            content
                .navigationDestination(for: TileRoute.self) { route in
                    destination(route)
                        .tileZoom(from: route.id, in: zoom, zooms)
                }
        }
    }

    @ViewBuilder private var content: some View {
        switch context.variant {
        case "printers":
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: Tokens.Spacing.m)], spacing: Tokens.Spacing.m) {
                    ForEach(context.printers.prefix(4)) { printer in
                        NavigationLink(value: TileRoute.printer(printer.id)) {
                            ZoomPrinterCard(printer: printer, context: context)
                        }
                        .buttonStyle(.plain)
                        .zoomSource(id: printer.id, in: zoom)
                        .printingPlaceholder(isLoading: isLoading, in: .rect(cornerRadius: Tokens.Radius.xl))
                        .disabled(isLoading)
                        .accessibilityIdentifier(context.id(printer.id))
                    }
                }
                .padding(Tokens.Spacing.l)
                recipeCard
            }
            .background(Backdrop.groupedBackground)
            .navigationTitle(context.text("Printers"))
        case "rows":
            List {
                Section(context.text("Recent")) {
                    ForEach(context.models.prefix(6)) { model in
                        NavigationLink(value: TileRoute.model(model.id)) {
                            HStack(spacing: Tokens.Spacing.m) {
                                KitEntries.ModelArt(model: model)
                                    .frame(width: Tokens.Size.thumbnail, height: Tokens.Size.thumbnail)
                                    .clipShape(.rect(cornerRadius: Tokens.Radius.m))
                                    .zoomSource(id: model.id, in: zoom)
                                VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                                    Text(context.text(model.name))
                                    Text(verbatim: "\(model.material) · \(model.minutes) min")
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .printingPlaceholder(isLoading: isLoading)
                        }
                        .disabled(isLoading)
                        .accessibilityIdentifier(context.id(model.id))
                    }
                }
                if context.flag("recipe") {
                    Section(context.text("Recipe")) { recipe }
                }
            }
            .navigationTitle(context.text("Library"))
        default:
            ScrollView {
                LazyVGrid(columns: columns, spacing: Tokens.Spacing.m) {
                    ForEach(context.models) { model in
                        NavigationLink(value: TileRoute.model(model.id)) {
                            ZoomModelCard(model: model, context: context)
                        }
                        .buttonStyle(.plain)
                        .zoomSource(id: model.id, in: zoom)
                        .printingPlaceholder(isLoading: isLoading, in: .rect(cornerRadius: Tokens.Radius.xl))
                        .disabled(isLoading)
                        .accessibilityIdentifier(context.id(model.id))
                    }
                }
                .padding(Tokens.Spacing.l)
                recipeCard
            }
            .background(Backdrop.groupedBackground)
            .overlay {
                if context.models.isEmpty {
                    ContentUnavailableView(context.text("No Models Yet"), systemImage: "cube",
                                           description: Text(context.text("Models you save from Discover show here.")))
                }
            }
            .navigationTitle(context.text("Library"))
        }
    }

    @ViewBuilder private var recipeCard: some View {
        if context.flag("recipe") {
            MotionRecipeCard(recipe: recipe)
                .padding(.horizontal, Tokens.Spacing.l)
                .padding(.bottom, Tokens.Spacing.l)
        }
    }

    private var recipe: MotionRecipe {
        MotionRecipe(context: context,
                     native: "matchedTransitionSource on the tile, and .navigationTransition(.zoom) on the page.",
                     timing: "The system's zoom spring, interactive: the swipe down follows the finger.",
                     haptic: "None: the motion is the feedback.",
                     reduced: "The system's push, a cross-fade when the device reduces motion.")
    }

    @ViewBuilder private func destination(_ route: TileRoute) -> some View {
        switch route {
        case .printer(let id):
            if let printer = Samples.printers.first(where: { $0.id == id }) { ZoomPrinterPage(printer: printer, context: context) }
        case .model(let id):
            if let model = Samples.models.first(where: { $0.id == id }) { ZoomModelPage(model: model, context: context) }
        }
    }
}

/// A tile's page, named by the id its tile zooms from.
private enum TileRoute: Hashable {
    case printer(String)
    case model(String)

    var id: String {
        switch self {
        case .printer(let id), .model(let id): id
        }
    }
}

private extension View {
    /// The zoom when it's on; the system's push otherwise.
    @ViewBuilder func tileZoom(from id: String, in namespace: Namespace.ID, _ on: Bool) -> some View {
        if on {
            zoomTransition(from: id, in: namespace)
        } else {
            self
        }
    }
}

/// A model card: its art square, then its name and how long it takes.
private struct ZoomModelCard: View {
    let model: Samples.Model
    let context: EntryContext

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            KitEntries.ModelArt(model: model)
                .aspectRatio(1, contentMode: .fit)
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(context.text(model.name))
                    .textRole(.header)
                    .font(.headline)
                    .lineLimit(2)
                Text(verbatim: "\(model.material) · \(model.minutes) min")
                    .textRole(.caption)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .padding(Tokens.Spacing.m)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .inCard(padding: 0)
        .clipShape(.rect(cornerRadius: Tokens.Radius.xl))
        .contentShape(.rect(cornerRadius: Tokens.Radius.xl))
        .accessibilityElement(children: .combine)
    }
}

/// The page a model card grows into.
private struct ZoomModelPage: View {
    let model: Samples.Model
    let context: EntryContext

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
                KitEntries.ModelArt(model: model)
                    .aspectRatio(4 / 3, contentMode: .fit)
                    .clipShape(.rect(cornerRadius: Tokens.Radius.xl))
                VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                    Text(context.text(model.name))
                        .textRole(.title)
                        .font(.largeTitle.bold())
                        .accessibilityAddTraits(.isHeader)
                    Text(context.text("By \(model.author)"))
                        .textRole(.body)
                        .foregroundStyle(.secondary)
                }
                VStack(spacing: Tokens.Spacing.s) {
                    LabeledContent(context.text("Material"), value: model.material)
                    Divider()
                    LabeledContent(context.text("Filament"), value: "\(model.grams) g")
                    Divider()
                    LabeledContent(context.text("Print time"), value: "\(model.minutes) min")
                    Divider()
                    LabeledContent(context.text("License"), value: model.license)
                }
                .inCard()
                Button { } label: { Label(context.text("Print…"), systemImage: "printer") }
                    .actionButton(.primary, fillsWidth: true)
                    .accessibilityIdentifier(context.id("print"))
            }
            .padding(Tokens.Spacing.l)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .background(Backdrop.groupedBackground)
        .navigationTitle(context.text(model.name))
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// A printer card: its tile, name and live state, and the job's progress.
private struct ZoomPrinterCard: View {
    let printer: Samples.Printer
    let context: EntryContext

    private var state: PrinterStateBadge.State { PrinterStateBadge.State(rawValue: printer.state.rawValue) ?? .idle }

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            HStack(spacing: Tokens.Spacing.m) {
                IconTile(systemImage: printer.systemImage, color: printer.color)
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                    Text(context.text(printer.name))
                        .textRole(.header)
                        .font(.headline)
                    Text(verbatim: printer.model)
                        .textRole(.caption)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            PrinterStateBadge(state, detail: printer.minutesLeft.map { Text(context.text("\($0) min left")) })
            if state == .printing || state == .paused {
                ProgressView(value: printer.progress)
                    .tint(Color(state.color))
                    .accessibilityLabel(Text(context.text("Progress")))
            }
        }
        .inCard()
        .contentShape(.rect(cornerRadius: Tokens.Radius.xl))
        .accessibilityElement(children: .combine)
    }
}

/// The live page a printer card grows into.
private struct ZoomPrinterPage: View {
    let printer: Samples.Printer
    let context: EntryContext

    private var state: PrinterStateBadge.State { PrinterStateBadge.State(rawValue: printer.state.rawValue) ?? .idle }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
                    PrinterStateBadge(state, detail: printer.job.map { Text(verbatim: $0) })
                    if state == .printing || state == .paused {
                        Text(printer.progress, format: .percent.precision(.fractionLength(0)))
                            .textRole(.number)
                            .font(.system(.largeTitle, design: .rounded, weight: .bold).monospacedDigit())
                        ProgressView(value: printer.progress)
                            .tint(Color(state.color))
                    }
                }
                .padding(.vertical, Tokens.Spacing.s)
            }
            Section(context.text("Temperatures")) {
                LabeledContent(context.text("Nozzle"), value: context.temperature(Double(printer.nozzle)))
                LabeledContent(context.text("Bed"), value: context.temperature(Double(printer.bed)))
            }
            Section(context.text("Printer")) {
                LabeledContent(context.text("Model"), value: printer.model)
                LabeledContent(context.text("Connection"), value: printer.connector)
            }
        }
        .navigationTitle(context.text(printer.name))
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Button to sheet

private struct ButtonToSheetStage: View {
    let context: EntryContext
    @Environment(\.presentsOnAppear) private var presentsOnAppear
    @Environment(\.forgeMotion) private var motion
    @Namespace private var zoom
    @State private var presented = false
    @State private var outcome: String?

    private var zooms: Bool { context.flag("zoom") && !motion.reduced }
    private var source: String { context.variant }

    private var detents: Set<PresentationDetent> {
        context.choice("detent") == "Large" ? [.large] : [.medium, .large]
    }

    var body: some View {
        NavigationStack {
            page
        }
        .sheet(isPresented: $presented) {
            sheet
                .tileZoom(from: source, in: zoom, zooms)
                .presentationDetents(detents)
        }
        .onAppear { if presentsOnAppear { presented = true } }
    }

    @ViewBuilder private var page: some View {
        switch context.variant {
        case "slice": slicePage
        case "add": addPage
        default: printPage
        }
    }

    @ViewBuilder private var sheet: some View {
        switch context.variant {
        case "slice": SliceSheet(context: context)
        case "add":
            AddPrinterSheet(context: context) { name in
                outcome = context.text("Added \(name)")
                presented = false
            }
        default:
            PrintOptionsSheet(context: context) { printer in
                outcome = context.text("Sent to \(printer)")
                presented = false
            }
        }
    }

    @ViewBuilder private var outcomeSection: some View {
        if let outcome {
            Section { Label(outcome, systemImage: "checkmark.circle.fill").foregroundStyle(.secondary) }
        }
    }

    @ViewBuilder private var recipeSection: some View {
        if context.flag("recipe") {
            Section(context.text("Recipe")) {
                MotionRecipe(context: context,
                             native: "matchedTransitionSource on the button (or its toolbar item), .navigationTransition(.zoom) on the sheet.",
                             timing: "The system's zoom into the detent; Slice's progress at slow (400 ms) steps.",
                             haptic: "None to open; Slice ends with a success haptic.",
                             reduced: "The sheet rises as usual, and Slice's progress jumps to the result.")
            }
        }
    }

    private var model: Samples.Model { Samples.models[0] }

    private var printPage: some View {
        List {
            outcomeSection
            Section {
                KitEntries.ModelArt(model: model)
                    .aspectRatio(16 / 9, contentMode: .fit)
                    .listRowInsets(EdgeInsets())
            }
            Section(context.text("Details")) {
                LabeledContent(context.text("Material"), value: model.material)
                LabeledContent(context.text("Filament"), value: "\(model.grams) g")
                LabeledContent(context.text("Print time"), value: "\(model.minutes) min")
                LabeledContent(context.text("License"), value: model.license)
            }
            recipeSection
        }
        .navigationTitle(context.text(model.name))
        .stickyBar(.bottom) {
            PresentationsEntries.BottomButton(title: context.text("Print…"), systemImage: "printer", id: context.id("print")) {
                presented = true
            }
            .zoomSource(id: "print", in: zoom)
            .padding(.horizontal, Tokens.Spacing.l)
            .padding(.bottom, Tokens.Spacing.s)
        }
    }

    private var slicePage: some View {
        PresentationsEntries.PlateCanvas(model: Samples.models[3])
            .overlay(alignment: .top) {
                if context.flag("recipe") || outcome != nil {
                    List { outcomeSection; recipeSection }
                        .scrollContentBackground(.hidden)
                        .frame(maxHeight: 300)
                }
            }
            .overlay(alignment: .bottomTrailing) {
                Button { presented = true } label: {
                    Label(context.text("Slice"), systemImage: "square.stack.3d.up.fill")
                        .font(.headline)
                        .padding(.horizontal, Tokens.Spacing.s)
                        .frame(minHeight: Tokens.Size.hitTarget)
                }
                .buttonStyle(.glassProminent)
                .zoomSource(id: "slice", in: zoom)
                .padding(Tokens.Spacing.l)
                .accessibilityIdentifier(context.id("slice"))
            }
            .navigationTitle(context.text(Samples.models[3].name))
            .navigationBarTitleDisplayMode(.inline)
    }

    private var addPage: some View {
        List {
            outcomeSection
            Section(context.text("Printers")) {
                ForEach(Samples.printers.prefix(3)) { printer in
                    HStack(spacing: Tokens.Spacing.m) {
                        IconTile(systemImage: printer.systemImage, color: printer.color, size: .small)
                        VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                            Text(context.text(printer.name))
                            Text(verbatim: "\(printer.model) · \(printer.connector)")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            recipeSection
        }
        .navigationTitle(context.text("Printers"))
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { presented = true } label: { Label(context.text("Add Printer"), systemImage: "plus") }
                    .accessibilityIdentifier(context.id("add"))
            }
            .zoomSource(id: "add", in: zoom)
        }
    }
}

/// Print's sheet: where, with what, how many.
private struct PrintOptionsSheet: View {
    let context: EntryContext
    let send: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var printer = Samples.printers[2].id
    @State private var filament = Samples.filaments[0].id
    @State private var copies = 1

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker(context.text("Printer"), selection: $printer) {
                        ForEach(Samples.printers.prefix(4)) { Text(context.text($0.name)).tag($0.id) }
                    }
                    Picker(context.text("Filament"), selection: $filament) {
                        ForEach(Samples.filaments) { Text(context.text($0.name)).tag($0.id) }
                    }
                    Stepper(value: $copies, in: 1...8) {
                        LabeledContent(context.text("Copies"), value: "\(copies)")
                    }
                }
                Section {
                    LabeledContent(context.text("Print time"), value: "\(Samples.models[0].minutes * copies) min")
                    LabeledContent(context.text("Filament"), value: "\(Samples.models[0].grams * copies) g")
                } footer: {
                    Text(context.text("Starting asks once more, with the printer's checks."))
                }
            }
            .navigationTitle(context.text("Print"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(role: .close) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(role: .confirm) {
                        send(Samples.printers.first { $0.id == printer }.map { context.text($0.name) } ?? "")
                    }
                    .accessibilityIdentifier(context.id("send"))
                }
            }
        }
    }
}

/// Slice's sheet: it slices as it opens, then shows what the slice made.
private struct SliceSheet: View {
    let context: EntryContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.forgeMotion) private var motion
    @Environment(\.isGallerySnapshot) private var isSnapshot
    @State private var progress = 0.0

    private var done: Bool { progress >= 1 }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
                if done {
                    SliceSummary(.init(printTime: .seconds(96 * 60), filamentGrams: 42, filamentMeters: 14.1, layers: 212,
                                       slicer: "OrcaSlicer", slicerVersion: "2.5.3"))
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                    Button { dismiss() } label: { Label(context.text("Print…"), systemImage: "printer") }
                        .actionButton(.primary, fillsWidth: true)
                        .transition(.opacity)
                } else {
                    VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                        Text(context.text("Slicing \(Samples.models[3].name)…"))
                            .textRole(.header)
                            .font(.headline)
                        ProgressView(value: progress)
                        Text(progress, format: .percent.precision(.fractionLength(0)))
                            .textRole(.number)
                            .font(.footnote.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .contentTransition(.numericText(value: progress))
                    }
                    .transition(.opacity)
                }
                Spacer(minLength: 0)
            }
            .padding(Tokens.Spacing.l)
            .paced(.forge(duration: Tokens.Motion.Duration.slow), value: progress)
            .sensoryFeedback(.success, trigger: done) { _, new in new }
            .navigationTitle(context.text("Slice"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(role: .close) { dismiss() } }
            }
        }
        .task {
            guard !isSnapshot, motion.duration(Tokens.Motion.Duration.slow) > 0 else {
                progress = 1
                return
            }
            for step in 1...5 {
                try? await Task.sleep(for: .seconds(motion.duration(Tokens.Motion.Duration.slow)))
                guard !Task.isCancelled else { return }
                progress = Double(step) / 5
            }
        }
    }
}

/// Add's sheet: the task sheet with a short printer form.
private struct AddPrinterSheet: View {
    let context: EntryContext
    let added: (String) -> Void
    @State private var name = ""
    @State private var address = ""
    @State private var connector = "Moonraker"

    private var isValid: Bool { !name.trimmingCharacters(in: .whitespaces).isEmpty && !address.isEmpty }

    var body: some View {
        TaskSheet(title: Text(context.text("Add Printer")), isValid: isValid, hasChanges: !name.isEmpty || !address.isEmpty,
                  discardWords: .init(question: Text(context.text("Discard this printer?")),
                                      discard: Text(context.text("Discard")), keepEditing: Text(context.text("Keep Editing"))),
                  onConfirm: { added(name) }) {
            Form {
                Section {
                    TextField(context.text("Name"), text: $name, prompt: Text(context.text("Workshop Voron")))
                    TextField(context.text("Address"), text: $address, prompt: Text(verbatim: "voron.local"))
                        .textInputAutocapitalization(.never)
                        .keyboardType(.URL)
                }
                Section {
                    Picker(context.text("Connection"), selection: $connector) {
                        ForEach(["Moonraker", "OctoPrint", "Export"], id: \.self) { Text(verbatim: $0).tag($0) }
                    }
                } footer: {
                    Text(context.text("Thingforge talks to the printer on this network only."))
                }
            }
        }
    }
}
