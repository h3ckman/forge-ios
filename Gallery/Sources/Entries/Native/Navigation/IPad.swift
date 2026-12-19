// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension NavigationEntries {
    static let keyboardShortcuts = GalleryEntry(
        id: "native.keyboard-shortcuts", name: "Keyboard shortcuts and the menu bar",
        summary: "The commands people reach for most, a key press away on iPad.",
        group: .navigation, layer: .native, platforms: [.iPad],
        variants: [Variant("buttons", "On Buttons"), Variant("menu", "In a Menu")],
        states: [.full, .disabled],
        controls: [.textLength],
        rules: [3, 43],
        builtFrom: [".keyboardShortcut(_:modifiers:)", "Button", "Menu", "CommandMenu (in the app's scene)"],
        usedIn: ["Create", "Library", "The live printer", "Search"],
        whenToUse: "For the frequent commands of a page, with the shortcuts people know from the Mac (⌘F, ⌘N, ⌘,). The same commands go in the app's menu bar, so they can be found there and by holding ⌘.",
        whenNotToUse: "Not as the only way to do something, and never for actions that move the printer or start a print without the preflight sheet.",
        motion: "None of its own: a shortcut does what tapping the button does. Holding ⌘ shows the system's shortcut list.",
        snippet: """
        Button("Slice Plate", systemImage: "square.stack.3d.up") { slice() }
            .keyboardShortcut("r", modifiers: .command)
        """,
        stage: .inline(minHeight: 480), backdrop: .grouped
    ) { context in
        KeyboardShortcutsStage(context: context)
    }

    static let hoverEffects = GalleryEntry(
        id: "native.hover-effects", name: "Pointer hover effects",
        summary: "How a tile answers the pointer on iPad with a trackpad or mouse.",
        group: .navigation, layer: .native, platforms: [.iPad],
        variants: [Variant("side-by-side", "Side by Side"), Variant("highlight", "Highlight"),
                   Variant("lift", "Lift"), Variant("automatic", "Automatic")],
        states: [.full],
        controls: [.textLength],
        rules: [3, 38, 43],
        builtFrom: [".hoverEffect(.highlight)", ".hoverEffect(.lift)", ".hoverEffect(.automatic)",
                    ".contentShape(.hoverEffect, _:)"],
        usedIn: ["Library's grid", "Discover's cards", "The Gallery's cards"],
        whenToUse: "On custom tappable tiles and cards, so the pointer shows what it will hit. Highlight for tiles in a grid, lift for cards that stand on their own; system controls already have theirs.",
        whenNotToUse: "Not on system controls (they bring their own), and not on content that does nothing when clicked.",
        motion: "Highlight morphs the pointer into a glow behind the tile; lift raises it with a shadow and a slight scale. Both follow the system's Reduce Motion.",
        snippet: """
        ModelTile(model)
            .contentShape(.hoverEffect, .rect(cornerRadius: radius))
            .hoverEffect(.lift)
        """,
        stage: .inline(minHeight: 300), backdrop: .grouped
    ) { context in
        HoverEffectsStage(context: context)
    }

    static let windowSizes = GalleryEntry(
        id: "native.window-sizes", name: "Window sizes",
        summary: "One page at the four layout classes an iPad window can take.",
        group: .navigation, layer: .native, platforms: [.iPad],
        variants: [Variant("all", "All Four"), Variant("compact", "Compact"), Variant("medium", "Medium"),
                   Variant("expanded", "Expanded"), Variant("large", "Large")],
        states: [.full],
        controls: [.textLength],
        rules: [3, 44],
        builtFrom: ["NavigationSplitView(columnVisibility:)", ".navigationSplitViewStyle(.balanced)", ".inspector(isPresented:)", ".onChange(of:)",
                    "WorkspaceLayout", ".measuresWorkspaceLayout()", "@Environment(\\.workspaceLayout)"],
        usedIn: ["Every screen"],
        whenToUse: "To lay out a page by the width its window has, never by device: a column in compact, list and detail in medium, a sidebar from expanded, and an inspector beside them in large. WorkspaceLayout is Thingforge's own layout class, measured from the window's width; Apple's size class is only compact or regular. The columns are always the system's split view and inspector: the layout class only picks which columns show at first.",
        whenNotToUse: "Never branch on iPhone or iPad: an iPad window can be any of these, and one in Slide Over is compact.",
        motion: "When a window is resized, columns appear and go with the system's own animation; with Reduce Motion they cross-fade.",
        snippet: """
        @Environment(\\.workspaceLayout) private var layout
        @State private var chosen: NavigationSplitViewVisibility?   // nil follows the layout class

        NavigationSplitView(columnVisibility: Binding(
            get: { chosen ?? (layout == .expanded || layout == .large ? .all : .doubleColumn) },
            set: { chosen = $0 })) { Sidebar() } content: { ModelList() } detail: { ModelDetail() }
            .navigationSplitViewStyle(.balanced)
            .inspector(isPresented: .constant(layout == .large)) { PrintSettings() }
            .onChange(of: layout) { chosen = nil }
        """,
        stage: .screen, backdrop: .grouped
    ) { context in
        WindowSizesStage(context: context)
    }
}

// MARK: - Keyboard shortcuts

private struct Shortcut: Identifiable {
    let id: String
    let title: String
    let systemImage: String
    let key: KeyEquivalent
    let modifiers: EventModifiers
    /// The key as it's printed on the keyboard.
    let keyName: String

    /// The shortcut as the menus write it: ⌃⌥⇧⌘ and the key.
    var glyphs: String {
        var glyphs = ""
        if modifiers.contains(.control) { glyphs += "⌃" }
        if modifiers.contains(.option) { glyphs += "⌥" }
        if modifiers.contains(.shift) { glyphs += "⇧" }
        if modifiers.contains(.command) { glyphs += "⌘" }
        return glyphs + keyName
    }

    static let all = [
        Shortcut(id: "scan", title: "New Scan", systemImage: "camera.viewfinder", key: "n", modifiers: [.command, .shift], keyName: "N"),
        Shortcut(id: "import", title: "Import File…", systemImage: "square.and.arrow.down", key: "o", modifiers: .command, keyName: "O"),
        Shortcut(id: "slice", title: "Slice Plate", systemImage: "square.stack.3d.up", key: "r", modifiers: .command, keyName: "R"),
        Shortcut(id: "camera", title: "Show Camera", systemImage: "video", key: "k", modifiers: [.command, .option], keyName: "K"),
        Shortcut(id: "find", title: "Find", systemImage: "magnifyingglass", key: "f", modifiers: .command, keyName: "F"),
        Shortcut(id: "settings", title: "Settings…", systemImage: "gearshape", key: ",", modifiers: .command, keyName: ","),
    ]
}

private struct KeyboardShortcutsStage: View {
    let context: EntryContext
    @State private var last: Shortcut?

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
            if context.variant == "menu" {
                menu
            } else {
                buttons
            }
            Group {
                if let last {
                    Label {
                        Text("Ran \(context.text(last.title)) (\(last.glyphs))")
                    } icon: {
                        Image(systemName: "keyboard")
                    }
                    .contentTransition(.opacity)
                } else {
                    Label {
                        Text("With a keyboard attached, press a shortcut or hold ⌘ to see them all. In the app they also sit in the menu bar, from the scene's `CommandMenu`.")
                    } icon: {
                        Image(systemName: "info.circle")
                    }
                }
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
        }
        .frame(maxWidth: 420)
        .disabled(context.state == .disabled)
        .animation(.forge(), value: last?.id)
    }

    private var buttons: some View {
        List {
            Section {
                ForEach(Shortcut.all) { shortcut in
                    Button {
                        last = shortcut
                    } label: {
                        LabeledContent {
                            Text(verbatim: shortcut.glyphs)
                                .monospaced()
                                .accessibilityLabel(Text("Shortcut \(shortcut.glyphs)"))
                        } label: {
                            Label(context.text(shortcut.title), systemImage: shortcut.systemImage)
                        }
                    }
                    .foregroundStyle(.primary)
                    .keyboardShortcut(shortcut.key, modifiers: shortcut.modifiers)
                    .accessibilityIdentifier(context.id(shortcut.id))
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .scrollDisabled(true)
        .formsStageHeight(420)
    }

    private var menu: some View {
        HStack(spacing: Tokens.Spacing.m) {
            Menu {
                Section(context.text("Printer")) {
                    ForEach(Shortcut.all) { shortcut in
                        Button(context.text(shortcut.title), systemImage: shortcut.systemImage) { last = shortcut }
                            .keyboardShortcut(shortcut.key, modifiers: shortcut.modifiers)
                    }
                }
            } label: {
                Label(context.text("Printer"), systemImage: "printer")
            }
            .buttonStyle(.bordered)
            .accessibilityIdentifier(context.id("menu"))
            Text("Open the menu: each item shows its shortcut at the trailing edge, drawn by the system.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: - Hover effects

private struct HoverEffectsStage: View {
    let context: EntryContext
    /// The tiles' width range grows with the text, so the grid drops to fewer, wider tiles at
    /// the largest sizes instead of breaking words.
    @ScaledMetric(relativeTo: .subheadline) private var tileMinimum: CGFloat = 120
    @ScaledMetric(relativeTo: .subheadline) private var tileMaximum: CGFloat = 180

    private var columns: [GridItem] {
        [GridItem(.adaptive(minimum: tileMinimum, maximum: tileMaximum), spacing: Tokens.Spacing.m)]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
            LazyVGrid(columns: columns, spacing: Tokens.Spacing.m) {
                if context.variant == "side-by-side" {
                    tile(Samples.models[0], effect: "highlight", caption: ".highlight")
                    tile(Samples.models[2], effect: "lift", caption: ".lift")
                    tile(Samples.models[3], effect: "automatic", caption: ".automatic")
                } else {
                    ForEach(Samples.models.prefix(3)) { model in
                        tile(model, effect: context.variant, caption: nil)
                    }
                }
            }
            Label("Move the pointer over a tile, with a trackpad or mouse on iPad.", systemImage: "cursorarrow.rays")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: 600)
    }

    private func tile(_ model: Samples.Model, effect: String, caption: String?) -> some View {
        VStack(spacing: Tokens.Spacing.s) {
            Button {} label: {
                VStack(spacing: Tokens.Spacing.s) {
                    IconTile(systemImage: model.systemImage, color: model.color, size: .large)
                    VStack(spacing: Tokens.Spacing.xxs) {
                        Text(context.text(model.name)).font(.subheadline.weight(.semibold))
                        Text(context.text(model.material)).font(.caption).foregroundStyle(.secondary)
                    }
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity)
                .inCard(padding: Tokens.Spacing.m, cornerRadius: Tokens.Radius.l)
                .contentShape(.hoverEffect, .rect(cornerRadius: Tokens.Radius.l))
            }
            .buttonStyle(.plain)
            .modifier(Hover(effect: effect))
            .accessibilityIdentifier(context.id("tile-\(model.id)"))
            if let caption {
                Text(verbatim: caption).font(.caption.monospaced()).foregroundStyle(.secondary)
            }
        }
    }
}

private struct Hover: ViewModifier {
    let effect: String

    func body(content: Content) -> some View {
        switch effect {
        case "highlight": content.hoverEffect(.highlight)
        case "lift": content.hoverEffect(.lift)
        default: content.hoverEffect(.automatic)
        }
    }
}

// MARK: - Window sizes

private struct WindowSizesStage: View {
    let context: EntryContext
    /// The narrowest window's least width, which keeps its caption's words whole; it grows with
    /// the caption's text.
    @ScaledMetric(relativeTo: .caption) private var leastWindowWidth: CGFloat = 96

    /// A width inside each class, from the layout tokens.
    private static func canvasWidth(_ layout: WorkspaceLayout) -> CGFloat {
        switch layout {
        case .compact: WorkspaceLayout.mediumMinWidth * 0.65
        case .medium: (WorkspaceLayout.mediumMinWidth + WorkspaceLayout.expandedMinWidth) / 2
        case .expanded: (WorkspaceLayout.expandedMinWidth + WorkspaceLayout.largeMinWidth) / 2
        case .large: WorkspaceLayout.largeMinWidth * 1.15
        }
    }

    private static let canvasHeight: CGFloat = 720

    var body: some View {
        ScrollView {
            Group {
                if let layout = WorkspaceLayout(rawValue: context.variant) {
                    window(layout)
                        .frame(maxWidth: layout == .compact ? 320 : .infinity)
                } else {
                    // One row at one scale where it fits, then two rows of two, then one row
                    // that scrolls sideways.
                    ViewThatFits(in: .horizontal) {
                        row(WorkspaceLayout.allCases)
                        VStack(spacing: Tokens.Spacing.l) {
                            row([.compact, .medium])
                            row([.expanded, .large])
                        }
                        ScrollView(.horizontal) {
                            row(WorkspaceLayout.allCases)
                        }
                        .contentMargins(0, for: .scrollContent)
                        .scrollClipDisabled()
                    }
                }
            }
            .frame(maxWidth: .infinity)
        }
        .contentMargins(Tokens.Spacing.l, for: .scrollContent)
        .scrollBounceBehavior(.basedOnSize)
    }

    private func row(_ layouts: [WorkspaceLayout]) -> some View {
        ProportionalRow(weights: layouts.map(Self.canvasWidth), leastWidth: leastWindowWidth, spacing: Tokens.Spacing.m) {
            ForEach(layouts, id: \.self) { layout in
                window(layout)
            }
        }
    }

    private func window(_ layout: WorkspaceLayout) -> some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
            ScaledPreview(canvas: CGSize(width: Self.canvasWidth(layout), height: Self.canvasHeight)) {
                SampleWorkspace(context: context).measuresWorkspaceLayout()
            }
            .clipShape(.rect(cornerRadius: Tokens.Radius.m))
            .overlay { RoundedRectangle(cornerRadius: Tokens.Radius.m).strokeBorder(.separator, lineWidth: 1) }
            Text(name(layout)).font(.caption.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
            Text(range(layout)).font(.caption2).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(context.id(layout.rawValue))
    }

    private func name(_ layout: WorkspaceLayout) -> LocalizedStringResource {
        switch layout {
        case .compact: "Compact"
        case .medium: "Medium"
        case .expanded: "Expanded"
        case .large: "Large"
        }
    }

    private func range(_ layout: WorkspaceLayout) -> LocalizedStringResource {
        let medium = Int(WorkspaceLayout.mediumMinWidth)
        let expanded = Int(WorkspaceLayout.expandedMinWidth)
        let large = Int(WorkspaceLayout.largeMinWidth)
        switch layout {
        case .compact: return "Under \(medium) pt: one column"
        case .medium: return "\(medium)–\(expanded - 1) pt: the list over the detail"
        case .expanded: return "\(expanded)–\(large - 1) pt: sidebar, list and detail"
        case .large: return "\(large) pt and wider: and the inspector"
        }
    }
}

/// Lays its views out in a row, each as wide as its weight's share of the row, so windows of
/// different widths are drawn at one scale. Its least width gives the narrowest view
/// `leastWidth`; it asks for that much when it's offered less or nothing, so `ViewThatFits` and
/// a sideways scroll view can tell when the row doesn't fit.
private struct ProportionalRow: Layout {
    let weights: [CGFloat]
    let leastWidth: CGFloat
    let spacing: CGFloat

    private func gaps(_ count: Int) -> CGFloat { spacing * CGFloat(max(0, count - 1)) }

    private func rowLeastWidth(count: Int) -> CGFloat {
        let used = weights.prefix(count)
        guard let smallest = used.min(), smallest > 0 else { return gaps(count) }
        return leastWidth * used.reduce(0, +) / smallest + gaps(count)
    }

    private func widths(for width: CGFloat, count: Int) -> [CGFloat] {
        let total = weights.prefix(count).reduce(0, +)
        let available = max(0, width - gaps(count))
        return weights.prefix(count).map { total > 0 ? available * $0 / total : 0 }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let least = rowLeastWidth(count: subviews.count)
        let offered = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? least
        let width = max(offered, least)
        let widths = widths(for: width, count: subviews.count)
        let height = zip(subviews, widths).map { $0.sizeThatFits(ProposedViewSize(width: $1, height: nil)).height }.max() ?? 0
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        for (subview, width) in zip(subviews, widths(for: bounds.width, count: subviews.count)) {
            subview.place(at: CGPoint(x: x, y: bounds.minY), anchor: .topLeading,
                          proposal: ProposedViewSize(width: width, height: nil))
            x += width + spacing
        }
    }
}

/// Library in the system's split view and inspector; the layout class it's measured at picks
/// only which columns show at first.
private struct SampleWorkspace: View {
    let context: EntryContext
    @Environment(\.workspaceLayout) private var layout
    @ScaledMetric(relativeTo: .largeTitle) private var heroSize: CGFloat = 64
    /// What the person changed, until the layout class changes; nil follows the class.
    @State private var chosenColumns: NavigationSplitViewVisibility?
    @State private var chosenInspector: Bool?
    @State private var compactColumn = NavigationSplitViewColumn.content

    // Read from the layout class as it's drawn, not set after it, so the split view never starts
    // from a narrower class's columns while the canvas is first measured.
    private var columns: Binding<NavigationSplitViewVisibility> {
        Binding(get: { chosenColumns ?? (layout == .expanded || layout == .large ? .all : .doubleColumn) },
                set: { chosenColumns = $0 })
    }

    private var showsInspector: Binding<Bool> {
        Binding(get: { chosenInspector ?? (layout == .large) }, set: { chosenInspector = $0 })
    }

    var body: some View {
        NavigationSplitView(columnVisibility: columns, preferredCompactColumn: $compactColumn) {
            column(sidebar).navigationSplitViewColumnWidth(220)
        } content: {
            column(list).navigationSplitViewColumnWidth(300)
        } detail: {
            column(detail)
        }
        // Columns side by side from the expanded width, as in Mail and Files. At medium widths
        // iOS still lays the list over a dimmed detail, as Mail does in portrait.
        .navigationSplitViewStyle(.balanced)
        .inspector(isPresented: showsInspector) {
            column(inspector).inspectorColumnWidth(Tokens.Size.inspectorWidth)
        }
        // The scaled canvas isn't a window, so it gets the size class a window that wide has.
        .environment(\.horizontalSizeClass, layout == .compact ? .compact : .regular)
        .onChange(of: layout) {
            chosenColumns = nil
            chosenInspector = nil
        }
    }

    private func column(_ panel: some View) -> some View {
        panel
            .padding(Tokens.Spacing.m)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Backdrop.groupedBackground)
            .toolbarVisibility(.hidden, for: .navigationBar)
    }

    private var sidebar: some View {
        panel {
            ForEach(NavigationEntries.ShellTab.allCases) { tab in
                Label(context.text(tab.title), systemImage: tab.systemImage)
                    .foregroundStyle(tab == .library ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
            }
            Text(context.text("Folders")).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                .padding(.top, Tokens.Spacing.s)
            Label(context.text("Minis"), systemImage: "figure.stand")
            Label(context.text("Household"), systemImage: "house")
        }
    }

    private var list: some View {
        panel {
            Text(context.text("Library")).font(.largeTitle.bold())
            ForEach(Samples.models.prefix(7)) { model in
                NavigationEntries.ModelRow(model: model, context: context)
            }
        }
    }

    private var detail: some View {
        panel {
            let model = Samples.models[1]
            Image(systemName: model.systemImage)
                .font(.system(size: heroSize))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 200)
                .background(model.color.gradient, in: .rect(cornerRadius: Tokens.Radius.l))
            Text(context.text(model.name)).font(.title.bold())
            Text(context.text("\(model.author) · \(model.license)")).foregroundStyle(.secondary)
            LabeledContent(context.text("Material"), value: context.text(model.material))
            LabeledContent(context.text("Print time"), value: NavigationEntries.duration(model.minutes))
        }
    }

    private var inspector: some View {
        panel {
            Text(context.text("Print settings")).font(.headline)
            LabeledContent(context.text("Printer"), value: context.text("Ender 3 Pro"))
            LabeledContent(context.text("Layer height"), value: "0.20 mm")
            LabeledContent(context.text("Infill"), value: "15%")
            LabeledContent(context.text("Supports"), value: context.text("Off"))
        }
    }

    private func panel(@ViewBuilder _ content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) { content() }
            .frame(maxHeight: .infinity, alignment: .top)
            .inCard()
    }
}
