// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

// The kit's navigation pieces: the horizontal menu, the bottom accessory's status, and the
// wrappers around SwiftUI's newest navigation APIs.

extension KitEntries {
    static let horizontalMenu = GalleryEntry(
        id: "kit.horizontal-menu", name: "Horizontal Menu",
        summary: "Switches what a page shows, from a row of glass chips under its title.",
        group: .navigation, layer: .component, status: .draft,
        variants: [Variant("text", "Text Only"), Variant("symbols", "Symbols"), Variant("counts", "With Counts"),
                   Variant("sticky", "Sticky Under a Bar")],
        states: [.full, .disabled],
        controls: [.textLength, .count("chips", "Chips", 2...8, initial: 5)],
        rules: [1, 2, 13, 33, 38, 43],
        builtFrom: ["ScrollView(.horizontal)", "GlassEffectContainer", ".glassEffect(.regular.interactive(), in: .capsule)",
                    ".glassEffectID", "ScrollViewReader", ".sensoryFeedback(.selection)", ".stickyBar"],
        usedIn: ["Gallery: entry page (variants)", "Library", "Discover"],
        whenToUse: "A page with several views of the same content, more than a segmented control holds or with counts or symbols: Library's kinds, Discover's sources.",
        whenNotToUse: "Two to four short, equal options: a Picker with tabsPickerStyle() is the native choice. Never for moving between places: that's the tab bar's job.",
        motion: "The selected chip's glass slides to the new chip and the row scrolls it to the center, with a selection haptic. With Reduce Motion the highlight moves at once.",
        snippet: """
        HorizontalMenu([
            .init("all", title: Text("All"), count: 128),
            .init("models", title: Text("Models"), systemImage: "cube", count: 84),
        ], selection: $selection)
        """,
        stage: .inline(minHeight: 320)
    ) { context in
        HorizontalMenuStage(context: context)
    }

    static let accessoryStatus = GalleryEntry(
        id: "kit.accessory-status", name: "Accessory Status",
        summary: "Live status in the tab bar's bottom accessory: a print, or the Gallery's environment bar.",
        group: .navigation, layer: .component, status: .draft,
        variants: [Variant("expanded", "Above the Bar"), Variant("inline", "Inline, Bar Minimized")],
        states: [.full, .empty],
        controls: [.textLength, .choice("kind", "Shows", ["Print", "Heating", "Tune"]),
                   .toggle("progress", "Progress ring", true)],
        rules: [6, 13, 39, 42],
        builtFrom: ["AccessoryStatus", ".statusAccessory", "TabView", ".minimizesTabBarOnScroll()",
                    "@Environment(\\.tabViewBottomAccessoryPlacement)"],
        usedIn: ["Gallery: environment bar", "Printer tab (a running print)"],
        whenToUse: "Something that keeps running while you use the rest of the app, such as a print, with one tap to its live page.",
        whenNotToUse: "Messages, one-off results or anything that finishes on its own: use a banner or a notification. Never for navigation.",
        motion: "The system grows the accessory out of the tab bar and moves it inline when the bar minimizes; the ring fills smoothly. With Reduce Motion it cross-fades.",
        snippet: """
        TabView { … }
            .statusAccessory {
                Button { showsPrint = true } label: {
                    AccessoryStatus(systemImage: "printer.fill", title: Text(printer.name),
                                    detail: Text("42% · 1 h 12 m"), inlineDetail: Text("42%"), progress: 0.42)
                }
            }
        """,
        stage: .screen, branchesAtRegularWidth: true
    ) { context in
        AccessoryStatusStage(context: context)
    }

    static let adaptations = GalleryEntry(
        id: "kit.adaptations", name: "Platform Wrappers",
        summary: "One small wrapper of ours around each SwiftUI API that's new or likely to change.",
        group: .navigation, layer: .component,
        variants: [Variant("tabs-picker", "Tabs Picker"), Variant("adaptive-panel", "Adaptive Panel"),
                   Variant("zoom", "Zoom Transition"), Variant("sticky-bar", "Sticky Bar")],
        states: [.full],
        controls: [.textLength],
        rules: [3, 13, 15, 38],
        builtFrom: [".tabsPickerStyle()", ".adaptivePanel(isPresented:title:)", ".zoomSource(id:in:)", ".zoomTransition(from:in:)",
                    ".stickyBar(_:)", ".statusAccessory", ".minimizesTabBarOnScroll()", "#available"],
        usedIn: ["Gallery: shell", "Gallery: entry page (Controls panel, States)", "Every Thingforge screen"],
        whenToUse: "Always, in place of the API it wraps: screens call the wrapper, so when iOS renames or replaces an API, the change is in one place (rule 13).",
        whenNotToUse: "For stable, long-standing APIs (List, NavigationStack, sheets): call them directly. Never add a wrapper that restyles what it wraps.",
        motion: "Each wrapper keeps the system's own motion: the zoom grows from its tile, the panel slides in as an inspector or rises as a sheet, tabs slide their highlight.",
        snippet: """
        Picker("Show", selection: $kind) { … }
            .tabsPickerStyle()
        page.adaptivePanel(isPresented: $showsSettings, title: Text("Print Settings")) { SettingsForm() }
        """,
        stage: .screen, branchesAtRegularWidth: true
    ) { context in
        AdaptationsStage(context: context)
    }
}

// MARK: - Shared sample pieces

extension KitEntries {
    /// A sample model's picture: its symbol on its color, in whatever shape holds it.
    struct ModelArt: View {
        let model: Samples.Model

        var body: some View {
            ZStack {
                Rectangle().fill(model.color.gradient)
                // Fits its tile at every text size: the tile, not the text, sets its size.
                Image(systemName: model.systemImage)
                    .resizable()
                    .scaledToFit()
                    .padding(Tokens.Spacing.s)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(.white)
            }
            .accessibilityHidden(true)
        }
    }

    /// A model as a list row: its picture, name, and material and weight.
    struct ModelRow: View {
        let model: Samples.Model
        let context: EntryContext

        var body: some View {
            HStack(spacing: Tokens.Spacing.m) {
                ModelArt(model: model)
                    .frame(width: Tokens.Size.thumbnail, height: Tokens.Size.thumbnail)
                    .clipShape(.rect(cornerRadius: Tokens.Radius.m))
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                    Text(context.text(model.name))
                        .font(.body)
                    Text(verbatim: "\(model.material) · \(model.grams) g")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)
        }
    }
}

// MARK: - Horizontal menu

private struct MenuCategory {
    let id: String
    let title: String
    let long: String
    let systemImage: String
    let count: Int

    static let all: [MenuCategory] = [
        MenuCategory(id: "all", title: "All", long: "Everything in the library", systemImage: "square.grid.2x2", count: 128),
        MenuCategory(id: "models", title: "Models", long: "Models from Discover", systemImage: "cube", count: 84),
        MenuCategory(id: "prints", title: "Prints", long: "Finished prints", systemImage: "printer", count: 31),
        MenuCategory(id: "captures", title: "Captures", long: "Object Capture scans", systemImage: "camera.viewfinder", count: 13),
        MenuCategory(id: "filament", title: "Filament", long: "Filament spools", systemImage: "circle.circle", count: 9),
        MenuCategory(id: "favorites", title: "Favorites", long: "Favorite models", systemImage: "star", count: 22),
        MenuCategory(id: "shared", title: "Shared", long: "Shared with me", systemImage: "person.2", count: 5),
        MenuCategory(id: "archived", title: "Archived", long: "Archived projects", systemImage: "archivebox", count: 47),
    ]
}

private struct HorizontalMenuStage: View {
    let context: EntryContext
    @State private var selection = "all"

    var body: some View {
        Group {
            if context.variant == "sticky" {
                sticky
            } else {
                VStack(spacing: Tokens.Spacing.l) {
                    menu
                    results
                        .padding(.horizontal, Tokens.Spacing.l)
                }
            }
        }
        .disabled(context.state == .disabled)
    }

    private var menu: some View {
        HorizontalMenu(items, selection: $selection)
            .accessibilityIdentifier(context.id("menu"))
    }

    private var items: [HorizontalMenu<String>.Item] {
        let symbols = context.variant != "text"
        let counts = context.variant == "counts" || context.variant == "sticky"
        return MenuCategory.all.prefix(context.count("chips")).map { category in
            HorizontalMenu<String>.Item(category.id, title: Text(context.text(category.title, long: category.long)),
                                        systemImage: symbols ? category.systemImage : nil,
                                        count: counts ? category.count : nil,
                                        accessibilityIdentifier: context.id(category.id))
        }
    }

    /// What the selected chip shows: a few models, different for each chip.
    private var models: [Samples.Model] {
        let offset = MenuCategory.all.firstIndex { $0.id == selection } ?? 0
        return (0..<3).map { Samples.models[(offset + $0) % Samples.models.count] }
    }

    private var results: some View {
        VStack(spacing: Tokens.Spacing.m) {
            ForEach(models) { model in
                KitEntries.ModelRow(model: model, context: context)
            }
        }
        .padding(Tokens.Spacing.m)
        .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
        .id(selection)
        .transition(.opacity)
        .paced(value: selection)
    }

    private var sticky: some View {
        ScrollView {
            LazyVStack(spacing: Tokens.Spacing.m) {
                ForEach(0..<24, id: \.self) { index in
                    KitEntries.ModelRow(model: Samples.models[(index + selectionOffset) % Samples.models.count], context: context)
                }
            }
            .padding(Tokens.Spacing.l)
        }
        .stickyBar { menu.padding(.vertical, Tokens.Spacing.xs) }
        .frame(height: 420)
        .background(Backdrop.groupedSurface)
        .clipShape(.rect(cornerRadius: Tokens.Radius.xl))
    }

    private var selectionOffset: Int { MenuCategory.all.firstIndex { $0.id == selection } ?? 0 }
}

// MARK: - Accessory status

private struct AccessoryStatusStage: View {
    let context: EntryContext
    @Environment(\.isGalleryThumbnail) private var isThumbnail
    @Environment(\.isGallerySnapshot) private var isSnapshot
    @State private var tab = 0
    @State private var position = ScrollPosition(edge: .top)
    @State private var progress = 0.42
    @State private var showsLive = false

    var body: some View {
        TabView(selection: $tab) {
            Tab(value: 0) { page(seed: 0) } label: { Label(context.text("Library"), systemImage: "books.vertical") }
            Tab(value: 1) { page(seed: 3) } label: { Label(context.text("Discover"), systemImage: "safari") }
            Tab(value: 2) { page(seed: 5) } label: { Label(context.text("Printer"), systemImage: "printer") }
        }
        .minimizesTabBarOnScroll()
        .statusAccessory(isEnabled: context.state == .full) {
            Button { showsLive = true } label: { status }
                .buttonStyle(.plain)
                .accessibilityIdentifier(context.id("accessory"))
        }
        .sheet(isPresented: $showsLive) { LivePrintSheet(context: context, progress: progress) }
        .task(id: context.variant) {
            guard !isThumbnail else { return }
            // A snapshot scrolls at once and holds still, so every picture shows the bar minimized.
            if context.variant == "inline" {
                if isSnapshot {
                    position.scrollTo(y: 600)
                    return
                }
                try? await Task.sleep(for: .milliseconds(600))
                withAnimation { position.scrollTo(y: 600) }
            }
            guard !isSnapshot else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(2))
                progress = progress >= 0.99 ? 0.05 : progress + 0.01
            }
        }
    }

    @ViewBuilder private var status: some View {
        let ring = context.flag("progress")
        switch context.choice("kind") {
        case "Heating":
            AccessoryStatus(systemImage: "flame.fill", title: Text(context.text("Workshop Voron")),
                            detail: Text(context.text("Heating · 180 / 240 °C")),
                            inlineDetail: Text(verbatim: "180 °C"), progress: ring ? 0.75 : nil)
        case "Tune":
            AccessoryStatus(systemImage: "wrench.adjustable.fill", title: Text("Tune"),
                            detail: Text(verbatim: "Dark · Thingforge · AX2"), inlineDetail: Text(verbatim: "AX2"))
        default:
            AccessoryStatus(systemImage: "printer.fill", title: Text(context.text("Ender 3 Pro")),
                            detail: Text(verbatim: context.text("tower.3mf") + " · "
                                         + progress.formatted(.percent.precision(.fractionLength(0)))),
                            inlineDetail: Text(progress, format: .percent.precision(.fractionLength(0))),
                            progress: ring ? progress : nil)
        }
    }

    private func page(seed: Int) -> some View {
        ScrollView {
            LazyVStack(spacing: Tokens.Spacing.m) {
                ForEach(0..<30, id: \.self) { index in
                    KitEntries.ModelRow(model: Samples.models[(index + seed) % Samples.models.count], context: context)
                }
            }
            .padding(Tokens.Spacing.l)
        }
        .scrollPosition($position)
        .background(Backdrop.groupedBackground)
    }
}

/// The page an accessory opens: the print, live.
private struct LivePrintSheet: View {
    let context: EntryContext
    let progress: Double
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
                    KitEntries.ModelArt(model: Samples.models[1])
                        .frame(height: 180)
                        .clipShape(.rect(cornerRadius: Tokens.Radius.xl))
                    PrinterStateBadge(.printing, detail: Text(progress, format: .percent.precision(.fractionLength(0))))
                    ProgressView(value: progress)
                    SliceSummary(.init(printTime: .seconds(7_080), filamentGrams: 31, layers: 412,
                                       slicer: "OrcaSlicer", slicerVersion: "2.5.3"))
                }
                .padding(Tokens.Spacing.l)
            }
            .navigationTitle(Text(context.text("Ender 3 Pro")))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", systemImage: "checkmark") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

// MARK: - Platform wrappers

private struct AdaptationsStage: View {
    let context: EntryContext
    @Environment(\.presentsOnAppear) private var presentsOnAppear
    @Namespace private var zoom
    @State private var kind = 0
    @State private var showsPanel = false
    @State private var opened: Samples.Model?
    @State private var layerHeight = 0.2
    @State private var infill = 15.0
    @State private var nozzle = 215.0

    var body: some View {
        Group {
            switch context.variant {
            case "adaptive-panel": panel
            case "zoom": zoomGrid
            case "sticky-bar": stickyBar
            default: tabsPicker
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Backdrop.groupedBackground)
    }

    private var tabsPicker: some View {
        ScrollView {
            VStack(spacing: Tokens.Spacing.l) {
                Picker("Show", selection: $kind) {
                    Text(context.text("Models")).tag(0)
                    Text(context.text("Prints")).tag(1)
                    Text(context.text("Captures")).tag(2)
                }
                .tabsPickerStyle()
                .accessibilityIdentifier(context.id("tabs-picker"))
                VStack(spacing: Tokens.Spacing.m) {
                    ForEach(0..<5, id: \.self) { index in
                        KitEntries.ModelRow(model: Samples.models[(index + kind * 3) % Samples.models.count], context: context)
                    }
                }
                .padding(Tokens.Spacing.m)
                .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
                .id(kind)
                .transition(.opacity)
            }
            .padding(Tokens.Spacing.l)
            .paced(value: kind)
        }
    }

    private var panel: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
                KitEntries.ModelArt(model: Samples.models[0])
                    .frame(height: 200)
                    .clipShape(.rect(cornerRadius: Tokens.Radius.xl))
                Text(context.text("Benchy")).font(.title2.bold())
                SliceSummary(.init(printTime: .seconds(3_120), filamentGrams: 14, layers: 240,
                                   slicer: "OrcaSlicer", slicerVersion: "2.5.3"))
                Button {
                    showsPanel.toggle()
                } label: {
                    Label("Settings", systemImage: "slider.horizontal.3")
                }
                .actionButton(.secondary)
                .accessibilityIdentifier(context.id("show-panel"))
            }
            .padding(Tokens.Spacing.l)
        }
        .adaptivePanel(isPresented: $showsPanel, title: Text(context.text("Print Settings"))) {
            Form {
                Section(context.text("Quality")) {
                    NumberEntry(Text(context.text("Layer height")), value: $layerHeight, in: 0.04...0.32, step: 0.04,
                                unit: "mm", fractionDigits: 2)
                    NumberEntry(Text(context.text("Infill")), value: $infill, in: 0...100, step: 5, unit: "%")
                }
                Section(context.text("Temperature")) {
                    NumberEntry(Text(context.text("Nozzle")), value: $nozzle, in: 180...300, step: 5, unit: "°C")
                }
            }
        }
        .onAppear { if presentsOnAppear { showsPanel = true } }
    }

    private var zoomGrid: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: Tokens.Spacing.m)], spacing: Tokens.Spacing.m) {
                ForEach(Samples.models) { model in
                    Button { opened = model } label: {
                        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                            KitEntries.ModelArt(model: model)
                                .aspectRatio(1, contentMode: .fit)
                                .clipShape(ConcentricRectangle())
                            Text(context.text(model.name)).font(.headline).lineLimit(2)
                        }
                        .padding(Tokens.Spacing.s)
                        .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
                        .containerShape(.rect(cornerRadius: Tokens.Radius.xl))
                    }
                    .buttonStyle(.plain)
                    .zoomSource(id: model.id, in: zoom)
                    .accessibilityIdentifier(context.id("tile.\(model.id)"))
                }
            }
            .padding(Tokens.Spacing.l)
        }
        .sheet(item: $opened) { model in
            ZoomedModel(model: model, context: context)
                .zoomTransition(from: model.id, in: zoom)
        }
    }

    private var stickyBar: some View {
        ScrollView {
            LazyVStack(spacing: Tokens.Spacing.m) {
                ForEach(0..<20, id: \.self) { index in
                    KitEntries.ModelRow(model: Samples.models[index % Samples.models.count], context: context)
                }
            }
            .padding(Tokens.Spacing.l)
        }
        .stickyBar(.bottom) {
            VStack(spacing: Tokens.Spacing.s) {
                Button { } label: { Label(context.text("Open on the Plate"), systemImage: "cube") }
                    .actionButton(.primary, fillsWidth: true)
                Button { } label: { Label(context.text("Add to Library"), systemImage: "folder.badge.plus") }
                    .actionButton(.secondary, fillsWidth: true)
            }
            .padding(.horizontal, Tokens.Spacing.l)
            .padding(.bottom, Tokens.Spacing.s)
        }
    }
}

private struct ZoomedModel: View {
    let model: Samples.Model
    let context: EntryContext
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
                    KitEntries.ModelArt(model: model)
                        .aspectRatio(4 / 3, contentMode: .fit)
                        .clipShape(.rect(cornerRadius: Tokens.Radius.xl))
                    Text(verbatim: "\(model.author) · \(model.license)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(Tokens.Spacing.l)
            }
            .navigationTitle(Text(context.text(model.name)))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                }
            }
        }
    }
}
