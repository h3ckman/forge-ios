// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

// The kit's navigation pieces: the horizontal menu, the bottom accessory's status, and the
// wrappers around SwiftUI's newest navigation APIs.

extension KitEntries {
    static let horizontalMenu = GalleryEntry(
        id: "kit.horizontal-menu", name: "Horizontal Menu",
        summary: "Secondary navigation under a title: switch the page, filter it, or jump through it.",
        group: .navigation, layer: .component, status: .needsReview,
        variants: [
            Variant("single", "Single Select", note: "Switches what the page shows, like the top menus in Health and Fitness."),
            Variant("filters", "Filter Chips", note: "Any number chosen, each with its count; All clears them."),
            Variant("anchors", "Anchors", note: "Jumps through a long page, and the highlight follows the section at the top."),
            Variant("sticky", "Sticky Under the Bar", note: "Stays under the bar as the page scrolls, with the scroll edge effect behind it."),
            Variant("tabs", "Native Tabs", note: "Two to four short options fit iOS's own tabs: the native choice."),
            Variant("text", "Text Only"),
            Variant("symbols", "Symbol and Text"),
            Variant("counts", "With Counts"),
        ],
        states: [.full, .disabled],
        controls: [.textLength, .count("chips", "Chips", 2...8, initial: 5)],
        rules: [1, 2, 13, 33, 38, 39, 42, 43],
        builtFrom: ["HorizontalMenu", "AnchoredSections", "ForEach(subviews:)", "ContainerValues", "ScrollView(.horizontal)",
                    "GlassEffectContainer", ".glassEffect(.regular.interactive(), in: .capsule)", "matchedGeometryEffect", "ScrollViewReader",
                    ".scrollPosition(id:anchor:)", ".sensoryFeedback(.selection)", ".stickyBar", ".crossFades(on:)",
                    ".tabsPickerStyle()", ".contentTransition(.numericText)"],
        usedIn: ["Gallery: Browse, entry page (variants), Rules, Type lab", "Library", "Discover", "Search", "Printer history",
                 "Model page (anchors)"],
        whenToUse: """
            A page with several views of the same content, more than a segmented control holds or with counts or \
            symbols: Library's shelves, Discover's sources (one selected). Filters that combine, with how many each \
            holds. A long page people read and come back to, as anchors. Put it under the bar so it stays.
            """,
        whenNotToUse: """
            Two to four short, equal options: a Picker with tabsPickerStyle() is the native choice. Never for moving \
            between places (the tab bar's job), and never two rows of chips on one page.
            """,
        motion: """
            One selected: the chosen chip's tint slides to the new chip at the standard token and the row scrolls it \
            to the center, with a selection haptic; the page cross-fades. Filters pop their checks and roll their \
            counts. Anchors scroll the page with the system's scroll, and the highlight follows. With Reduce Motion \
            the highlight moves and the page changes at once.
            """,
        snippet: """
            HorizontalMenu(selection: $shelf) {
                Text("All").tag("all").menuCount(128)
                Label("Models", systemImage: "cube").tag("models").menuCount(84)
            }
            // filters:
            HorizontalMenu(selection: $chosen) {
                ForEach(materials, id: \\.self) { Text(verbatim: $0).tag($0) }
            } all: {
                Text("All").menuCount(63)
            }
            // anchors:
            AnchoredSections {
                ForEach(sections) { Label($0.title, systemImage: $0.symbol).tag($0.id) }
            } section: { id in ModelSection(id) }
            """,
        stage: .inline(minHeight: 420), changed: "2026-12-15"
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
                    ".buttonStyle(.card)", ".stickyBar(_:)", ".statusAccessory", ".minimizesTabBarOnScroll()", "#available"],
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
        @Environment(\.dynamicTypeSize) private var typeSize

        var body: some View {
            // The picture goes above the words at the accessibility sizes, so a name keeps the
            // row's width and never breaks mid-word.
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: Tokens.Spacing.s))
                                                      : AnyLayout(HStackLayout(spacing: Tokens.Spacing.m))
            return layout {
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
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        }
    }
}

// MARK: - Horizontal menu

private struct MenuCategory: Identifiable {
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
    @State private var filters: Set<String> = ["PLA"]

    var body: some View {
        Group {
            switch context.variant {
            case "filters": filtered
            case "anchors": anchors
            case "sticky": sticky
            case "tabs": tabs
            default:
                VStack(spacing: Tokens.Spacing.l) {
                    menu
                    results.padding(.horizontal, Tokens.Spacing.l)
                }
            }
        }
        .frame(maxWidth: 560)
        .disabled(context.state == .disabled)
    }

    private var menu: some View {
        HorizontalMenu(selection: $selection) { items }
            .accessibilityIdentifier(context.id("menu"))
    }

    private var categories: [MenuCategory] { Array(MenuCategory.all.prefix(context.count("chips"))) }

    @ViewBuilder private var items: some View {
        let symbols = context.variant != "text"
        let counts = context.variant == "counts" || context.variant == "sticky"
        ForEach(categories) { category in
            Group {
                if symbols {
                    Label { Text(context.text(category.title, long: category.long)) } icon: {
                        Image(systemName: category.systemImage)
                    }
                } else {
                    Text(context.text(category.title, long: category.long))
                }
            }
            .tag(category.id)
            .menuCount(counts ? category.count : nil)
            .accessibilityIdentifier(context.id(category.id))
        }
    }

    private var selectionOffset: Int { MenuCategory.all.firstIndex { $0.id == selection } ?? 0 }

    /// What the selected chip shows: a few models, different for each chip.
    private var models: [Samples.Model] {
        (0..<3).map { Samples.models[(selectionOffset * 2 + $0) % Samples.models.count] }
    }

    private func card(_ models: [Samples.Model]) -> some View {
        VStack(spacing: Tokens.Spacing.m) {
            ForEach(models) { model in
                KitEntries.ModelRow(model: model, context: context)
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity)
        .inCard(padding: Tokens.Spacing.m)
    }

    private var results: some View {
        card(models).crossFades(on: selection)
    }

    // MARK: Native tabs

    private var tabs: some View {
        VStack(spacing: Tokens.Spacing.l) {
            Picker(context.text("Show"), selection: $selection) {
                ForEach(MenuCategory.all.prefix(3)) { Text(context.text($0.title)).tag($0.id) }
            }
            .tabsPickerStyle()
            .accessibilityIdentifier(context.id("tabs"))
            card(models).crossFades(on: selection)
        }
        .padding(.horizontal, Tokens.Spacing.l)
    }

    // MARK: Filters

    private static let materials = ["PLA", "PETG", "TPU", "PLA Silk"]

    private var filtered: some View {
        let shown = Samples.models.filter { filters.isEmpty || filters.contains($0.material) }
        return VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
            HorizontalMenu(selection: $filters) {
                ForEach(Self.materials, id: \.self) { material in
                    Text(verbatim: material)
                        .tag(material)
                        .menuCount(Samples.models.filter { $0.material == material }.count)
                        .accessibilityIdentifier(context.id(material.lowercased()))
                }
            } all: {
                Text(context.text("All"))
                    .menuCount(Samples.models.count)
                    .accessibilityIdentifier(context.id("all"))
            }
            .accessibilityIdentifier(context.id("filters"))
            Text(context.text("\(shown.count) of \(Samples.models.count) models"))
                .textRole(.caption)
                .font(.footnote.monospacedDigit())
                .foregroundStyle(.secondary)
                .contentTransition(.numericText(value: Double(shown.count)))
                .padding(.horizontal, Tokens.Spacing.l)
            card(shown).padding(.horizontal, Tokens.Spacing.l)
        }
        .paced(.forge(), value: filters, moves: true)
    }

    // MARK: Anchors

    private var anchors: some View {
        let model = Samples.models[0]
        return AnchoredSections {
            ForEach(AnchorSection.all) { section in
                Label { Text(context.text(section.title)) } icon: { Image(systemName: section.systemImage) }
                    .tag(section.id)
                    .accessibilityIdentifier(context.id(section.id))
            }
        } section: { (id: String) in
            AnchorSectionView(section: AnchorSection.all.first { $0.id == id } ?? AnchorSection.all[0], model: model,
                              context: context)
        }
        .frame(height: 460)
        .background(Backdrop.groupedBackground)
        .clipShape(.rect(cornerRadius: Tokens.Radius.xl))
        .accessibilityIdentifier(context.id("anchors"))
    }

    // MARK: Sticky

    private var sticky: some View {
        ScrollView {
            LazyVStack(spacing: Tokens.Spacing.m) {
                ForEach(0..<24, id: \.self) { index in
                    KitEntries.ModelRow(model: Samples.models[(index + selectionOffset) % Samples.models.count], context: context)
                }
            }
            .padding(Tokens.Spacing.l)
            .crossFades(on: selection)
        }
        .stickyBar { menu.padding(.vertical, Tokens.Spacing.xs) }
        .frame(height: 420)
        .background(Backdrop.groupedSurface)
        .clipShape(.rect(cornerRadius: Tokens.Radius.xl))
    }
}

/// A section of a model's page, for the anchors.
private struct AnchorSection: Identifiable {
    let id: String
    let title: String
    let systemImage: String

    static let all: [AnchorSection] = [
        AnchorSection(id: "about", title: "About", systemImage: "info.circle"),
        AnchorSection(id: "settings", title: "Print Settings", systemImage: "slider.horizontal.3"),
        AnchorSection(id: "files", title: "Files", systemImage: "doc"),
        AnchorSection(id: "makes", title: "Makes", systemImage: "camera"),
        AnchorSection(id: "license", title: "License", systemImage: "checkmark.seal"),
    ]
}

private struct AnchorSectionView: View {
    let section: AnchorSection
    let model: Samples.Model
    let context: EntryContext

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            Text(context.text(section.title))
                .textRole(.title)
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)
            if section.id == "settings" {
                RowsCard {
                    LabeledContent(context.text("Material"), value: model.material)
                    LabeledContent(context.text("Layer height"), value: context.length(0.2))
                    LabeledContent(context.text("Infill"), value: "15%")
                    LabeledContent(context.text("Supports"), value: context.text("None"))
                }
            } else {
                VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                    content
                }
                .inCard()
            }
        }
    }

    @ViewBuilder private var content: some View {
        switch section.id {
        case "about":
            KitEntries.ModelArt(model: model)
                .aspectRatio(16 / 9, contentMode: .fit)
                .clipShape(.rect(cornerRadius: Tokens.Radius.l))
            Text(context.text("The classic test print: overhangs, bridges, small details and a chimney, in under an hour."))
                .textRole(.body)
        case "files":
            ForEach(["benchy.3mf", "benchy.stl", "benchy-0.2mm.gcode"], id: \.self) { file in
                Label(file, systemImage: file.hasSuffix("gcode") ? "doc.text" : "cube")
                    .frame(minHeight: Tokens.Size.hitTarget, alignment: .leading)
            }
        case "makes":
            HStack(spacing: Tokens.Spacing.s) {
                ForEach(Samples.models.prefix(3)) { make in
                    KitEntries.ModelArt(model: make)
                        .aspectRatio(1, contentMode: .fit)
                        .clipShape(.rect(cornerRadius: Tokens.Radius.m))
                }
            }
            Text(context.text("3 makes from people who printed it"))
                .font(.footnote)
                .foregroundStyle(.secondary)
        default:
            LabeledContent(context.text("License"), value: model.license)
            Text(context.text("Share and change it, with credit to \(model.author)."))
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: - Accessory status

private struct AccessoryStatusStage: View {
    let context: EntryContext
    @Environment(\.isGalleryThumbnail) private var isThumbnail
    @Environment(\.forgeMotion) private var motion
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
                withAnimation(motion.resolveMovement(.forge())) { position.scrollTo(y: 600) }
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
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { dismiss() }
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
                .inCard(padding: Tokens.Spacing.m)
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
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.card)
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
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { dismiss() }
                }
            }
        }
    }
}
