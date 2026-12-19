// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// The native entries in this group: iOS's own controls, as Apple ships them (`docs/ui/gallery.md`).
enum CollectionsAndCardsEntries {
    static let all: [GalleryEntry] = [lazyGrids, shelves, grid, viewThatFits]

    static let lazyGrids = GalleryEntry(
        id: "native.lazy-grids", name: "Lazy grids", summary: "Model tiles in columns that fit the window.",
        group: .collectionsAndCards, layer: .native,
        variants: [Variant("adaptive", "Adaptive"), Variant("fixed", "Fixed Columns"),
                   Variant("sections", "Sections, Pinned Headers"), Variant("masonry", "Two Columns, Varied Heights")],
        states: [.full, .empty, .loading, .error],
        controls: [.items, .count("columns", "Columns (fixed)", 2...4, initial: 2), .textLength],
        rules: [3, 13, 22, 38],
        builtFrom: ["LazyVGrid", "GridItem(.adaptive(minimum:))", "GridItem(.flexible())", "LazyVGrid(columns:pinnedViews:)",
                    "Section(content:header:)", "Layout", "ConcentricRectangle", ".matchedTransitionSource(id:in:)",
                    ".navigationTransition(.zoom(sourceID:in:))"],
        usedIn: ["Projects", "Discover", "Captures"],
        whenToUse: "For things people recognize by their picture: models, captures, catalog results. Adaptive columns fit two on an iPhone and more as the window widens, with no size-class code. Pinned section headers when the grid is grouped, by material or by folder. Two columns of varied heights for pictures that aren't square, like captures.",
        whenNotToUse: "Not for things read by name or status, like printers or print history; use a list. Not for a handful of items in a row; use a shelf. Not varied heights for things people compare side by side.",
        motion: "A tile grows into its page with the zoom transition and shrinks back on the way out. A pinned header is pushed off by the next one. With Reduce Motion the page fades in.",
        snippet: """
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150))]) {
            ForEach(models) { model in
                NavigationLink(value: model) { ModelTile(model) }
                    .matchedTransitionSource(id: model.id, in: zoom)
            }
        }
        """,
        stage: .screen
    ) { context in
        GridStage(context: context)
    }

    static let shelves = GalleryEntry(
        id: "native.shelves", name: "Scrolling shelves", summary: "A row of cards that scrolls sideways and settles on a card.",
        group: .collectionsAndCards, layer: .native,
        variants: [Variant("view-aligned", "View Aligned"), Variant("paging", "Paging"), Variant("transitions", "Scroll Transitions"),
                   Variant("hero", "Hero Pages with Dots")],
        states: [.full, .empty, .loading, .error],
        controls: [.items, .textLength],
        rules: [13, 22, 38, 39],
        builtFrom: ["ScrollView(.horizontal)", ".scrollTargetLayout()", ".scrollTargetBehavior(.viewAligned)",
                    ".scrollTargetBehavior(.paging)", ".containerRelativeFrame(_:count:span:spacing:)", ".scrollTransition",
                    ".scrollPosition(id:)", "TabView(selection:)", ".tabViewStyle(.page(indexDisplayMode:))",
                    ".indexViewStyle(.page(backgroundDisplayMode:))"],
        usedIn: ["Discover (Featured, New)", "Projects (Recent)"],
        whenToUse: "For a short, browsable set inside a longer page: featured models, recent projects. View aligned shows the next card peeking in; paging shows one big card at a time; hero pages with dots lead a page with a few big pictures. In the app, use the kit's Shelf, which is built from these.",
        whenNotToUse: "Not for the main content of a screen (use a grid), and not for more than about twenty items; hero pages for five or fewer. Keep scroll transitions subtle; motion tied to scrolling must explain something.",
        motion: "Cards track the finger and settle on a card's edge. Scroll transitions shrink and dim cards as they leave; with Reduce Motion they only dim. The page dots follow the page.",
        snippet: """
        ScrollView(.horizontal) {
            LazyHStack(spacing: 12) {
                ForEach(models) { ModelCard($0)
                    .containerRelativeFrame(.horizontal, count: 5, span: 2, spacing: 12) }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.viewAligned)
        """,
        stage: .inline(minHeight: 320)
    ) { context in
        ShelfStage(context: context)
    }

    static let grid = GalleryEntry(
        id: "native.grid", name: "Grid", summary: "A table of facts with columns that line up, such as a spec sheet.",
        group: .collectionsAndCards, layer: .native,
        variants: [Variant("spec", "Spec Table"), Variant("compare", "Comparison"), Variant("spanning", "Spanning Cells")],
        states: [.full, .loading],
        controls: [.textLength],
        rules: [35, 42, 44],
        builtFrom: ["Grid(alignment:horizontalSpacing:verticalSpacing:)", "GridRow", ".gridColumnAlignment(_:)", ".gridCellColumns(_:)",
                    ".gridCellUnsizedAxes(.horizontal)", "Divider", "@Environment(\\.dynamicTypeSize)"],
        usedIn: ["Printer details (specs)", "Filament comparison", "Slice summary"],
        whenToUse: "A few rows of facts whose columns should line up: a printer's build volume and limits, filaments side by side, a slice's summary. Every cell sizes to its column's widest.",
        whenNotToUse: "Not for many rows that scroll (a list), and not for pictures (a lazy grid). At the largest text sizes, stack each row instead of squeezing columns (rule 44).",
        motion: "None of its own; values change in place.",
        snippet: """
        Grid(alignment: .leading) {
            GridRow {
                Text("Build volume")
                Text("220 × 220 × 250 mm").gridColumnAlignment(.trailing)
            }
            Divider().gridCellUnsizedAxes(.horizontal)
        }
        """,
        stage: .inline(minHeight: 320)
    ) { context in
        GridTableStage(context: context)
    }

    static let viewThatFits = GalleryEntry(
        id: "native.view-that-fits", name: "ViewThatFits", summary: "Picks the first layout that fits the space it's given.",
        group: .collectionsAndCards, layer: .native,
        variants: [Variant("stats", "Stat Row"), Variant("actions", "Buttons"), Variant("title", "Title")],
        states: [.full],
        controls: [.count("width", "Width (pt)", 140...600, initial: 360), .textLength],
        rules: [3, 43, 44],
        builtFrom: ["ViewThatFits(in: .horizontal)", "HStack", "Grid", "VStack", "Group(subviews:transform:)", "Menu", ".labelStyle(.iconOnly)"],
        usedIn: ["Printer header (stats)", "Widgets", "Model detail (actions)"],
        whenToUse: "A row that should stay one row while it fits, then step down: four stats become a two-by-two grid, labeled buttons become icons and then a menu, a long name gives way to a short one. It works at every width and text size without size-class code.",
        whenNotToUse: "Not for choosing a whole page's layout; that follows the window's layout class (rule 3). Never step down to something that drops information without another way to reach it.",
        motion: "None: it swaps to the layout that fits. Drag the width to watch it step down.",
        snippet: """
        ViewThatFits(in: .horizontal) {
            HStack { stats }
            Grid { GridRow { nozzle; bed }; GridRow { time; layer } }
            VStack(alignment: .leading) { stats }
        }
        """,
        stage: .inline(minHeight: 340)
    ) { context in
        FitsStage(context: context)
    }
}

// MARK: - Lazy grids

private struct GridStage: View {
    let context: EntryContext
    @Namespace private var zoom

    var body: some View {
        let items = ListSamples.items(context.listsRowCount(context.itemCount))
        NavigationStack {
            ScrollView {
                switch context.variant {
                case "sections": sections(items)
                case "masonry": masonry(items)
                default: plain(items)
                }
            }
            .listsContentState(context, isEmpty: items.isEmpty)
            .navigationTitle(context.text("Models"))
            .navigationDestination(for: ListSampleItem.self) { item in
                ListsModelDetail(item: item, context: context)
                    .navigationTransition(.zoom(sourceID: item.id, in: zoom))
            }
            .accessibilityIdentifier(context.id("grid"))
        }
    }

    private func plain(_ items: [ListSampleItem]) -> some View {
        LazyVGrid(columns: columns, spacing: Tokens.Spacing.m) {
            ForEach(items) { tile($0) }
        }
        .padding(Tokens.Spacing.l)
    }

    /// Models by material, each material's header pinned while its tiles scroll under it.
    private func sections(_ items: [ListSampleItem]) -> some View {
        let materials = Dictionary(grouping: items, by: \.model.material)
        return LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: Tokens.Spacing.m, alignment: .top)],
                         spacing: Tokens.Spacing.m, pinnedViews: [.sectionHeaders]) {
            ForEach(materials.keys.sorted(), id: \.self) { material in
                Section {
                    ForEach(materials[material] ?? []) { tile($0) }
                } header: {
                    HStack(alignment: .firstTextBaseline) {
                        Text(context.text(material)).font(.headline)
                        Spacer()
                        Text(context.text("\(materials[material]?.count ?? 0) models"))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, Tokens.Spacing.s)
                    .frame(maxWidth: .infinity)
                    .background(.bar)
                    .accessibilityAddTraits(.isHeader)
                }
            }
        }
        .padding(.horizontal, Tokens.Spacing.l)
        .padding(.bottom, Tokens.Spacing.l)
    }

    /// Two columns that each stack at their own pace, for pictures of different shapes. VoiceOver
    /// reads the tiles in order, across the columns, not one column and then the other.
    private func masonry(_ items: [ListSampleItem]) -> some View {
        MasonryLayout(spacing: Tokens.Spacing.m) {
            ForEach(items) { item in
                tile(item, aspect: Self.aspects[item.id % Self.aspects.count])
            }
        }
        .padding(Tokens.Spacing.l)
    }

    private static let aspects: [CGFloat] = [1, 3 / 4, 4 / 3, 2 / 3, 1, 5 / 4]

    private func tile(_ item: ListSampleItem, aspect: CGFloat = 1) -> some View {
        NavigationLink(value: item) {
            GridTile(item: item, context: context, aspect: aspect)
        }
        .buttonStyle(.plain)
        .matchedTransitionSource(id: item.id, in: zoom)
        .accessibilityIdentifier(context.id("tile.\(item.id)"))
    }

    private var columns: [GridItem] {
        if context.variant == "fixed" {
            Array(repeating: GridItem(.flexible(), spacing: Tokens.Spacing.m, alignment: .top), count: context.count("columns"))
        } else {
            [GridItem(.adaptive(minimum: 150), spacing: Tokens.Spacing.m, alignment: .top)]
        }
    }
}

/// Two columns of varied heights, items alternating between them. One `Layout` rather than a
/// stack per column, so VoiceOver reads the items in data order; it isn't lazy.
private struct MasonryLayout: Layout {
    let spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.replacingUnspecifiedDimensions().width
        return CGSize(width: width, height: frames(for: subviews, width: width).map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (subview, frame) in zip(subviews, frames(for: subviews, width: bounds.width)) {
            subview.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: ProposedViewSize(frame.size))
        }
    }

    private func frames(for subviews: Subviews, width: CGFloat) -> [CGRect] {
        let columnWidth = (width - spacing) / 2
        var tops: [CGFloat] = [0, 0]
        return subviews.indices.map { index in
            let column = index % 2
            let height = subviews[index].sizeThatFits(ProposedViewSize(width: columnWidth, height: nil)).height
            let frame = CGRect(x: CGFloat(column) * (columnWidth + spacing), y: tops[column], width: columnWidth, height: height)
            tops[column] += height + spacing
            return frame
        }
    }
}

/// A model's tile: its art, name, a second line and its license (D-33).
private struct GridTile: View {
    let item: ListSampleItem
    let context: EntryContext
    var aspect: CGFloat = 1

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            ShelfArt(model: item.model)
                .aspectRatio(aspect, contentMode: .fit)
                .clipShape(ConcentricRectangle())
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(item.name(context))
                    .font(.headline)
                    .lineLimit(2)
                Text(item.detail(context))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Label(item.model.license, systemImage: "c.circle")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, Tokens.Spacing.xs)
            .padding(.bottom, Tokens.Spacing.xs)
        }
        .padding(Tokens.Spacing.s)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.fill.quaternary, in: .rect(cornerRadius: Tokens.Radius.l))
        .containerShape(.rect(cornerRadius: Tokens.Radius.l))
        .contentShape(.rect(cornerRadius: Tokens.Radius.l))
        .accessibilityElement(children: .combine)
    }
}

/// Stand-in art for a model: its symbol on its own color.
private struct ShelfArt: View {
    let model: Samples.Model

    var body: some View {
        Rectangle()
            .fill(model.color.gradient)
            .overlay {
                Image(systemName: model.systemImage)
                    .font(.largeTitle)
                    .foregroundStyle(.white)
            }
            .accessibilityHidden(true)
    }
}

// MARK: - Shelves

private struct ShelfStage: View {
    let context: EntryContext
    @State private var position: Int?
    @State private var page = 0
    @Environment(\.forgeMotion) private var motion

    var body: some View {
        let limit = context.variant == "hero" ? 5 : 20
        let items = ListSamples.items(context.listsRowCount(min(context.itemCount, limit)))
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            HStack(alignment: .firstTextBaseline) {
                Text(context.text("Featured"))
                    .font(.title3.weight(.semibold))
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                if isPaging, !items.isEmpty {
                    Text(context.text("\((position ?? 0) + 1) of \(items.count)"))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                        .accessibilityIdentifier(context.id("page"))
                }
            }
            .padding(.horizontal, Tokens.Spacing.l)
            Group {
                if context.variant == "hero" {
                    hero(items)
                } else {
                    behavior(
                        ScrollView(.horizontal) {
                            LazyHStack(spacing: isPaging ? 0 : Tokens.Spacing.m) {
                                ForEach(items) { item in
                                    card(item)
                                }
                            }
                            .scrollTargetLayout()
                        }
                        .scrollPosition(id: $position)
                        .scrollIndicators(.hidden)
                    )
                }
            }
            .frame(minHeight: items.isEmpty ? 200 : nil)
            .listsContentState(context, isEmpty: items.isEmpty)
            .accessibilityIdentifier(context.id("shelf"))
        }
    }

    private var isPaging: Bool { context.variant == "paging" }

    /// Big pages, one at a time, with the system's page dots under them.
    private func hero(_ items: [ListSampleItem]) -> some View {
        TabView(selection: $page) {
            ForEach(items) { item in
                ShelfCard(item: item, context: context, wide: true)
                    .padding(.horizontal, Tokens.Spacing.l)
                    .padding(.bottom, Tokens.Spacing.xxl)
                    .tag(item.id)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .always))
        .indexViewStyle(.page(backgroundDisplayMode: .always))
        .frame(height: 300)
    }

    @ViewBuilder private func behavior(_ scroll: some View) -> some View {
        if isPaging {
            scroll.scrollTargetBehavior(.paging)
        } else {
            scroll
                .scrollTargetBehavior(.viewAligned)
                .contentMargins(.horizontal, Tokens.Spacing.l, for: .scrollContent)
        }
    }

    @ViewBuilder private func card(_ item: ListSampleItem) -> some View {
        let base = ShelfCard(item: item, context: context, wide: isPaging)
        if isPaging {
            base
                .padding(.horizontal, Tokens.Spacing.l)
                .containerRelativeFrame(.horizontal)
        } else if context.variant == "transitions" {
            let reduced = motion.reduced
            base
                .containerRelativeFrame(.horizontal, count: 5, span: 2, spacing: Tokens.Spacing.m)
                .scrollTransition { content, phase in
                    content
                        .scaleEffect(phase.isIdentity || reduced ? 1 : 0.88)
                        .opacity(phase.isIdentity ? 1 : 0.55)
                }
        } else {
            base.containerRelativeFrame(.horizontal, count: 5, span: 2, spacing: Tokens.Spacing.m)
        }
    }
}

private struct ShelfCard: View {
    let item: ListSampleItem
    let context: EntryContext
    let wide: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            ShelfArt(model: item.model)
                .aspectRatio(wide ? 16 / 9 : 1, contentMode: .fit)
                .clipShape(.rect(cornerRadius: Tokens.Radius.l))
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(item.name(context))
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text(context.text(item.model.author))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(context.id("card.\(item.id)"))
    }
}

// MARK: - Grid

private struct GridTableStage: View {
    let context: EntryContext
    @Environment(\.dynamicTypeSize) private var typeSize

    private var printer: Samples.Printer { Samples.printers[0] }

    var body: some View {
        GroupBox {
            switch context.variant {
            case "compare": compare
            case "spanning": spanning
            default: spec
            }
        } label: {
            Text(title)
                .accessibilityAddTraits(.isHeader)
        }
        .groupBoxStyle(.card(cornerRadius: Tokens.Radius.l))
        .frame(maxWidth: 520)
        .redacted(reason: context.state == .loading ? .placeholder : [])
        .accessibilityIdentifier(context.id("table"))
    }

    private var title: String {
        switch context.variant {
        case "compare": context.text("Filaments")
        case "spanning": context.text("Slice summary")
        default: context.text(printer.model)
        }
    }

    /// At accessibility text sizes each row stacks its label over its value (rule 44).
    private var stacks: Bool { typeSize.isAccessibilitySize }

    private var specs: [(String, String)] {
        [
            (context.text("Build volume"), "220 × 220 × 250 mm"),
            (context.text("Nozzle"), context.text("0.4 mm, up to \(ListSamples.celsius(260))")),
            (context.text("Bed"), context.text("Up to \(ListSamples.celsius(110))")),
            (context.text("Firmware"), "Klipper"),
            (context.text("Connector"), context.text(printer.connector)),
        ]
    }

    @ViewBuilder private var spec: some View {
        if stacks {
            VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
                ForEach(specs, id: \.0) { label, value in
                    VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                        Text(label).foregroundStyle(.secondary)
                        Text(value)
                    }
                }
            }
        } else {
            Grid(alignment: .leading, horizontalSpacing: Tokens.Spacing.l, verticalSpacing: Tokens.Spacing.s) {
                ForEach(Array(specs.enumerated()), id: \.offset) { index, spec in
                    if index > 0 {
                        Divider().gridCellUnsizedAxes(.horizontal)
                    }
                    GridRow {
                        Text(spec.0).foregroundStyle(.secondary)
                        Text(spec.1)
                            .multilineTextAlignment(.trailing)
                            .gridColumnAlignment(.trailing)
                    }
                }
            }
        }
    }

    /// Filaments side by side; the remaining amount is a number as well as a bar (rule 42).
    @ViewBuilder private var compare: some View {
        let header = [context.text("Filament"), context.text("Nozzle"), context.text("Bed"), context.text("Left")]
        if stacks {
            VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
                ForEach(Samples.filaments.prefix(4)) { filament in
                    VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                        swatch(filament)
                        Text("\(header[1]) \(ListSamples.celsius(filament.nozzle)) · \(header[2]) \(ListSamples.celsius(filament.bed))")
                            .foregroundStyle(.secondary)
                        Text("\(header[3]) \(filament.remaining.formatted(.percent.precision(.fractionLength(0))))")
                            .foregroundStyle(.secondary)
                    }
                }
            }
        } else {
            Grid(alignment: .leading, horizontalSpacing: Tokens.Spacing.m, verticalSpacing: Tokens.Spacing.s) {
                GridRow {
                    ForEach(Array(header.enumerated()), id: \.offset) { index, title in
                        Text(title)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .gridColumnAlignment(index == 0 ? .leading : .trailing)
                    }
                }
                Divider().gridCellUnsizedAxes(.horizontal)
                ForEach(Samples.filaments.prefix(4)) { filament in
                    GridRow {
                        swatch(filament)
                        Text(ListSamples.celsius(filament.nozzle)).monospacedDigit()
                        Text(ListSamples.celsius(filament.bed)).monospacedDigit()
                        Text(filament.remaining, format: .percent.precision(.fractionLength(0))).monospacedDigit()
                    }
                }
            }
        }
    }

    private func swatch(_ filament: Samples.Filament) -> some View {
        HStack(spacing: Tokens.Spacing.xs) {
            Circle()
                .fill(filament.color)
                .overlay(Circle().strokeBorder(.secondary.opacity(0.4), lineWidth: 1))
                .frame(width: Tokens.Size.statusDot, height: Tokens.Size.statusDot)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text(context.text(filament.name)).lineLimit(1)
                Text(context.text(filament.material)).font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    /// Headings that span every column, over rows that line up across sections.
    @ViewBuilder private var spanning: some View {
        let model = Samples.models[1]
        Grid(alignment: .leading, horizontalSpacing: Tokens.Spacing.m, verticalSpacing: Tokens.Spacing.s) {
            GridRow {
                Label(context.text(model.name), systemImage: model.systemImage)
                    .font(.subheadline.weight(.semibold))
                    .gridCellColumns(3)
            }
            GridRow {
                Text(context.text("Time")).foregroundStyle(.secondary)
                Text(ListSamples.duration(model.minutes)).gridColumnAlignment(.trailing)
                Text(context.text("est.")).font(.caption).foregroundStyle(.secondary)
            }
            GridRow {
                Text(context.text("Filament")).foregroundStyle(.secondary)
                Text("\(model.grams) g")
                Text(context.text(model.material)).font(.caption).foregroundStyle(.secondary)
            }
            Divider().gridCellUnsizedAxes(.horizontal)
            GridRow {
                Label(context.text("Ender 3 Pro"), systemImage: "printer.fill")
                    .font(.subheadline.weight(.semibold))
                    .gridCellColumns(3)
            }
            GridRow {
                Text(context.text("Layer")).foregroundStyle(.secondary)
                Text("0.2 mm")
                Text(context.text("Standard")).font(.caption).foregroundStyle(.secondary)
            }
            GridRow {
                Text(context.text("Nozzle")).foregroundStyle(.secondary)
                Text(ListSamples.celsius(235))
                Text(context.text("PETG profile")).font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - ViewThatFits

private struct FitsStage: View {
    let context: EntryContext
    @State private var width: Double

    init(context: EntryContext) {
        self.context = context
        _width = State(initialValue: Double(context.count("width")))
    }

    private var printer: Samples.Printer { Samples.printers[0] }

    var body: some View {
        VStack(spacing: Tokens.Spacing.l) {
            Group {
                switch context.variant {
                case "actions": actions
                case "title": title
                default: stats
                }
            }
            .inCard(padding: Tokens.Spacing.m, cornerRadius: Tokens.Radius.l)
            .frame(width: width, alignment: .leading)
            .overlay {
                RoundedRectangle(cornerRadius: Tokens.Radius.l)
                    .strokeBorder(.secondary.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    .accessibilityHidden(true)
            }
            .accessibilityIdentifier(context.id("fits"))
            VStack(spacing: Tokens.Spacing.xs) {
                Slider(value: $width, in: 140...600) {
                    Text("Width")
                } minimumValueLabel: {
                    Image(systemName: "arrow.right.and.line.vertical.and.arrow.left").accessibilityLabel(Text("Narrow"))
                } maximumValueLabel: {
                    Image(systemName: "arrow.left.and.line.vertical.and.arrow.right").accessibilityLabel(Text("Wide"))
                }
                .accessibilityIdentifier(context.id("width"))
                Text("\(Int(width)) pt")
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: 360)
        }
        .onChange(of: context.count("width")) { _, new in width = Double(new) }
    }

    private func stat(_ label: String, _ value: String, _ symbol: String) -> some View {
        Label {
            VStack(alignment: .leading, spacing: 0) {
                Text(value).font(.headline.monospacedDigit())
                Text(label).font(.caption).foregroundStyle(.secondary)
            }
            .fixedSize()
        } icon: {
            Image(systemName: symbol).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var statViews: some View {
        stat(context.text("Nozzle"), ListSamples.celsius(printer.nozzle), "flame")
        stat(context.text("Bed"), ListSamples.celsius(printer.bed), "square.3.layers.3d.bottom.filled")
        stat(context.text("Left"), ListSamples.duration(printer.minutesLeft ?? 0), "clock")
        stat(context.text("Layer"), "84/200", "square.stack.3d.up")
    }

    /// One row, then two by two, then a column.
    private var stats: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Tokens.Spacing.l) { statViews }
            Group(subviews: statViews) { views in
                Grid(alignment: .leading, horizontalSpacing: Tokens.Spacing.l, verticalSpacing: Tokens.Spacing.m) {
                    GridRow { views[0]; views[1] }
                    GridRow { views[2]; views[3] }
                }
            }
            VStack(alignment: .leading, spacing: Tokens.Spacing.m) { statViews }
        }
    }

    /// Labeled buttons, then symbols only (each keeps its label for VoiceOver), then a menu.
    private var actions: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Tokens.Spacing.s) { buttons(iconOnly: false) }
            HStack(spacing: Tokens.Spacing.s) { buttons(iconOnly: true) }
            Menu {
                buttons(iconOnly: false)
            } label: {
                Label(context.text("Actions"), systemImage: "ellipsis.circle")
            }
            .buttonStyle(.bordered)
        }
    }

    @ViewBuilder private func buttons(iconOnly: Bool) -> some View {
        actionButton(context.text("Pause"), "pause.fill", iconOnly)
        actionButton(context.text("Light"), "lightbulb", iconOnly)
        actionButton(context.text("Camera"), "video", iconOnly)
    }

    private func actionButton(_ title: String, _ symbol: String, _ iconOnly: Bool) -> some View {
        Button {} label: {
            if iconOnly {
                Label(title, systemImage: symbol).labelStyle(.iconOnly)
            } else {
                Label(title, systemImage: symbol).labelStyle(.titleAndIcon)
            }
        }
        .buttonStyle(.bordered)
    }

    /// The full name with its state, then the name, then the short name.
    private var title: some View {
        ViewThatFits(in: .horizontal) {
            Text(context.text("\(printer.name) · \(printer.model) · \(ListSamples.state(printer, context))"))
            Text(context.text("\(printer.name) · \(ListSamples.state(printer, context))"))
            Text(context.text(printer.name))
            Text(context.text("Ender"))
        }
        .font(.headline)
        .lineLimit(1)
    }
}
