// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// The native entries in this group: iOS's own controls, as Apple ships them (`docs/ui/gallery.md`).
enum GlassAndOverlaysEntries {
    static let all: [GalleryEntry] = [glassButtons, glassEffect, glassStates, glassMorphing, materials, mediaOverlays,
                                       concentricShapes, backgroundExtension]

    static let glassButtons = GalleryEntry(
        id: "native.glass-buttons", name: "Glass button styles",
        summary: "Floating buttons over a canvas, a photo or the camera.",
        group: .glassAndOverlays, layer: .native,
        // Loading means Slice at work, so only the variants with Slice show it.
        variants: [Variant("palette", "Tool palette"), Variant("styles", "Glass and Prominent"),
                   Variant("shapes", "Shapes", states: [.full, .disabled]),
                   Variant("sizes", "Sizes", states: [.full, .disabled]),
                   Variant("menu", "With a menu", states: [.full, .disabled]),
                   Variant("toggles", "Toggle chips", states: [.full, .disabled])],
        states: [.full, .loading, .disabled],
        controls: [.textLength, .choice("axis", "Palette", ["Vertical", "Horizontal"])],
        rules: [1, 13, 23, 33, 38, 43, 45],
        builtFrom: [".buttonStyle(.glass)", ".buttonStyle(.glassProminent)", ".tint(.accentFill)", ".glass(.clear)", ".buttonBorderShape(_:)",
                    ".controlSize(_:)", "GlassEffectContainer", ".glassEffect(.regular.interactive(), in: .capsule)",
                    "Menu", "Toggle(isOn:).toggleStyle(.button)", "ProgressView"],
        usedIn: ["Plate", "Model page", "Capture", "Live printer"],
        whenToUse: "A control that floats over full-bleed content: plate tools, a play button on a photo, the capture controls. Prominent glass for the one action that moves the task on; plain glass for the rest. Group neighboring tools in one capsule. A glass menu button keeps rarer actions one tap away; glass toggle chips switch what the canvas shows. While Slice runs, its button keeps its place and shows progress.",
        whenNotToUse: "On a solid page, in a list or a form: use the bordered styles there. Never on content such as cards. Never more than one prominent button in a group.",
        motion: "Glass flexes and brightens under the finger and settles on a spring; the selected tool's highlight slides to it; a menu grows out of its glass button. With Reduce Motion the highlight moves at once and the menu fades.",
        snippet: """
        GlassEffectContainer {
            VStack(spacing: 0) {
                ForEach(tools) { tool in toolButton(tool) }
            }
            .glassEffect(.regular.interactive(), in: .capsule)
        }
        Button("Slice") { slice() }
            .buttonStyle(.glassProminent).tint(.accentFill)
        """,
        backdrop: .photo
    ) { context in
        GlassButtonsStage(context: context)
    }

    static let glassEffect = GalleryEntry(
        id: "native.glass-effect", name: "glassEffect",
        summary: "Liquid Glass behind a custom floating control.",
        group: .glassAndOverlays, layer: .native,
        variants: [Variant("regular", "Regular"), Variant("clear", "Clear"), Variant("tinted", "Tinted"),
                   Variant("interactive", "Interactive"), Variant("identity", "Identity (off)"),
                   Variant("tinted-all", "Don't: tint every piece",
                           note: "Tint on every piece leaves nothing standing out. Tint only the one primary piece (HIG Color).")],
        states: [.full, .disabled],
        controls: [.textLength, .choice("shape", "Shape", ["Capsule", "Circle", "Rounded rectangle", "Concentric"]),
                   .choice("tint", "Tint", ["Accent", "Printing", "Heating"])],
        rules: [1, 13, 33, 41, 45],
        builtFrom: [".glassEffect(_:in:)", "Glass.regular", "Glass.clear", "Glass.identity", ".tint(_:)", ".interactive()",
                    "ConcentricRectangle", "GlassEffectContainer(spacing:)", ".accessibilityAddTraits(.isToggle)"],
        usedIn: ["Plate", "Capture", "Live printer"],
        whenToUse: "A floating control iOS has no component for: a printer's status button over the camera, the plate's tool capsule. Words over a camera or a photo (a hint, a readout) sit on a dark scrim capsule by default; glass is for the controls, and the richer option for words only where they stay legible with Reduce Transparency and Increase Contrast, as on this status capsule (rule 33). Glass pieces that sit together share one container. Regular reads over anything; clear only over rich media with bold content on top; tint only the one primary piece.",
        whenNotToUse: "On bars, sheets, menus, toggles or buttons: iOS already gives them glass. On content (cards, rows, captions over a render use a material). Never tint every capsule. To take glass away in one state, use Glass.identity rather than a second view, so the layout doesn't jump.",
        motion: "Interactive glass squashes a little under the finger and springs back; the light moving across it is toned down with Reduce Motion. Regular, clear and tinted glass don't move.",
        snippet: """
        Label("Printing · 42 %", systemImage: "printer.fill")
            .padding()
            .glassEffect(.regular.interactive(), in: .capsule)
        """,
        backdrop: .photo
    ) { context in
        GlassEffectStage(context: context)
    }

    static let glassMorphing = GalleryEntry(
        id: "native.glass-morphing", name: "Glass morphing",
        summary: "Glass containers and morphing: glass that blends when close and morphs as controls come and go.",
        group: .glassAndOverlays, layer: .native,
        variants: [Variant("expand", "Expanding toolbar"), Variant("merge", "Merging shapes"), Variant("union", "Union"),
                   Variant("steps", "One action becomes three")],
        controls: [.toggle("container", "In a container", true),
                   .choice("transition", "Transition", ["Morph", "Materialize"]),
                   .toggle("union", "Unite the zoom buttons", true)],
        rules: [1, 13, 33, 38, 39],
        builtFrom: ["GlassEffectContainer(spacing:)", ".glassEffectID(_:in:)", ".glassEffectTransition(.matchedGeometry)",
                    ".glassEffectTransition(.materialize)", ".glassEffectUnion(id:namespace:)", "@Namespace"],
        usedIn: ["Plate", "Capture", "G-code view"],
        whenToUse: "Floating controls that belong together: put them in one container so they read as one surface, blend when they come close, and grow out of each other when a toolbar opens, or when one action becomes three as a task moves on (Continue, then Start, then Review, Flip and Finish).",
        whenNotToUse: "Controls far apart on the screen, or ones iOS draws (toolbars already group and morph). Don't morph for decoration: only when the controls really change.",
        motion: "Tools grow out of the button that opens them and melt back into it; shapes blend like droplets as they approach. Materialize fades glass in place instead. With Reduce Motion it cross-fades.",
        snippet: """
        GlassEffectContainer(spacing: 12) {
            HStack {
                if expanded {
                    ForEach(tools) { tool in
                        toolButton(tool)
                            .glassEffect(.regular.interactive(), in: .circle)
                            .glassEffectID(tool.id, in: namespace)
                    }
                }
                toggleButton
                    .glassEffect(.regular.interactive(), in: .circle)
                    .glassEffectID("toggle", in: namespace)
            }
        }
        """,
        backdrop: .photo
    ) { context in
        GlassMorphingStage(context: context)
    }

    static let backgroundExtension = GalleryEntry(
        id: "native.background-extension", name: "Background extension",
        summary: "Background extension under bars: hero art that runs on under the bars, and the scroll edge effect.",
        group: .glassAndOverlays, layer: .native,
        variants: [Variant("navigation-bar", "Under a navigation bar"), Variant("sidebar", "Under a sidebar"),
                   Variant("edge-effect", "Scroll edge effect", states: [.full]), Variant("bottom-bar", "Over a bottom bar")],
        states: [.full, .loading],
        controls: [.textLength, .toggle("extend", "Background extension", true),
                   .choice("edge", "Top edge", ["Soft", "Hard"])],
        rules: [1, 3, 7, 13, 33],
        builtFrom: [".backgroundExtensionEffect()", ".scrollEdgeEffectStyle(_:for:)", "NavigationStack",
                    "NavigationSplitView", ".toolbar", ".safeAreaBar(edge: .bottom)", ".redacted(reason: .placeholder)"],
        usedIn: ["Model page", "Discover"],
        whenToUse: "A model's hero image or a Discover banner at the top of a page with floating controls, or beside a sidebar or inspector on iPad: the art seems to carry on under the glass. Leave the soft edge effect on everywhere. A custom bar of our own at the bottom (the Print bar) goes in a safe-area bar, so content scrolls under it with the same edge effect as a toolbar.",
        whenNotToUse: "More than once a screen, and never on the live 3D canvas or the camera, which draw their own frame. A hard edge only where half-visible content under the bar would mislead.",
        motion: "None of its own: the extension and the edge effect follow scrolling directly, with or without Reduce Motion.",
        snippet: """
        ScrollView {
            hero
                .backgroundExtensionEffect()
            details
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
        """,
        stage: .screen, backdrop: .photo
    ) { context in
        BackgroundExtensionStage(context: context)
    }
}

// MARK: - Glass button styles

private struct GlassButtonsStage: View {
    let context: EntryContext

    var body: some View {
        Group {
            switch context.variant {
            case "styles": styles
            case "shapes": shapes
            case "sizes": sizes
            case "menu": GlassMenuButtons(context: context)
            case "toggles": GlassToggleChips(context: context)
            default: GlassToolPalette(context: context)
            }
        }
        .disabled(context.state == .disabled)
    }

    private var styles: some View {
        VStack(spacing: Tokens.Spacing.l) {
            HStack(spacing: Tokens.Spacing.m) {
                Button(context.text("Preview", long: "Preview the layers")) {}
                    .buttonStyle(.glass)
                    .accessibilityIdentifier(context.id("glass"))
                GlassSliceButton(context: context, showsSymbol: false)
                    .accessibilityIdentifier(context.id("prominent"))
            }
            HStack(spacing: Tokens.Spacing.m) {
                Button(context.text("Share"), systemImage: "square.and.arrow.up") {}
                    .buttonStyle(.glass)
                Button(context.text("Print"), systemImage: "printer.fill") {}
                    .buttonStyle(.glassProminent).tint(.accentFill)
            }
            HStack(spacing: Tokens.Spacing.m) {
                Button(context.text("Clear glass", long: "Clear glass over the photo"), systemImage: "camera.aperture") {}
                    .buttonStyle(.glass(.clear))
                    .accessibilityIdentifier(context.id("clear"))
            }
        }
    }

    private var shapes: some View {
        VStack(spacing: Tokens.Spacing.l) {
            HStack(spacing: Tokens.Spacing.m) {
                Button(context.text("Capsule"), systemImage: "capsule") {}
                    .buttonBorderShape(.capsule)
                Button(context.text("Circle"), systemImage: "plus") {}
                    .labelStyle(.iconOnly)
                    .buttonBorderShape(.circle)
                Button(context.text("Rounded"), systemImage: "square.on.square") {}
                    .buttonBorderShape(.roundedRectangle)
            }
            .buttonStyle(.glass)
            HStack(spacing: Tokens.Spacing.m) {
                Button(context.text("Capsule"), systemImage: "capsule.fill") {}
                    .buttonBorderShape(.capsule)
                Button(context.text("Circle"), systemImage: "checkmark") {}
                    .labelStyle(.iconOnly)
                    .buttonBorderShape(.circle)
                Button(context.text("Rounded"), systemImage: "app.fill") {}
                    .buttonBorderShape(.roundedRectangle)
            }
            .buttonStyle(.glassProminent).tint(.accentFill)
        }
        .accessibilityIdentifier(context.id("shapes"))
    }

    private var sizes: some View {
        VStack(spacing: Tokens.Spacing.m) {
            ForEach(GlassControlSize.allCases) { size in
                HStack(spacing: Tokens.Spacing.m) {
                    Button(context.text("Slice")) {}
                        .buttonStyle(.glassProminent).tint(.accentFill)
                    Button(context.text("Preview")) {}
                        .buttonStyle(.glass)
                    Button(context.text("More"), systemImage: "ellipsis") {}
                        .labelStyle(.iconOnly)
                        .buttonStyle(.glass)
                        .buttonBorderShape(.circle)
                }
                .controlSize(size.controlSize)
                .accessibilityIdentifier(context.id("size-\(size.rawValue)"))
            }
        }
    }
}

/// Slice, the one prominent action. While it runs (the Loading state) it keeps its place and
/// shows progress in the button, and a tap cancels (rule 22: loading keeps the layout).
private struct GlassSliceButton: View {
    let context: EntryContext
    var showsSymbol = true

    var body: some View {
        if context.state == .loading {
            Button {} label: {
                HStack(spacing: Tokens.Spacing.s) {
                    ProgressView()
                        .tint(.white)
                    Text(context.text("Slicing · 42 %", long: "Slicing for Ender 3 Pro · 42 %")).monospacedDigit()
                }
            }
            .buttonStyle(.glassProminent).tint(.accentFill)
            .accessibilityLabel(Text(context.text("Slicing, 42 %")))
            .accessibilityHint(Text(context.text("Cancels slicing")))
        } else if showsSymbol {
            Button(context.text("Slice", long: "Slice for Ender 3 Pro"), systemImage: "square.stack.3d.up.fill") {}
                .buttonStyle(.glassProminent).tint(.accentFill)
        } else {
            Button(context.text("Slice", long: "Slice for Ender 3 Pro")) {}
                .buttonStyle(.glassProminent).tint(.accentFill)
        }
    }
}

/// Menus from glass buttons: a labeled Arrange menu, a More menu in a circle, and a plate
/// picker whose label shows the choice. Each grows from its button.
private struct GlassMenuButtons: View {
    let context: EntryContext
    @State private var plate = "Plate 1"
    @State private var copies = 1

    var body: some View {
        VStack(spacing: Tokens.Spacing.l) {
            HStack(spacing: Tokens.Spacing.m) {
                Menu {
                    Button(context.text("Arrange All"), systemImage: "square.grid.2x2") {}
                    Button(context.text("Center on Plate"), systemImage: "scope") {}
                    Button(context.text("Lay Flat"), systemImage: "arrow.down.to.line") {}
                    Divider()
                    Picker(selection: $copies) {
                        ForEach([1, 2, 4, 8], id: \.self) { Text(context.text("\($0) copies")).tag($0) }
                    } label: {
                        Label(context.text("Copies"), systemImage: "square.on.square")
                    }
                    .pickerStyle(.menu)
                } label: {
                    Label(context.text("Arrange", long: "Arrange the plate"), systemImage: "square.grid.3x3.middle.filled")
                }
                .accessibilityIdentifier(context.id("arrange"))

                Menu {
                    Button(context.text("Duplicate"), systemImage: "plus.square.on.square") {}
                    Button(context.text("Split to Parts"), systemImage: "square.split.2x2") {}
                    Button(context.text("Remove"), systemImage: "trash", role: .destructive) {}
                } label: {
                    Label(context.text("More"), systemImage: "ellipsis")
                        .labelStyle(.iconOnly)
                }
                .buttonBorderShape(.circle)
                .accessibilityIdentifier(context.id("more"))
            }
            .buttonStyle(.glass)
            .controlSize(.large)

            Menu {
                Picker(selection: $plate) {
                    ForEach(["Plate 1", "Plate 2", "Plate 3"], id: \.self) { Text(context.text($0)).tag($0) }
                } label: {
                    EmptyView()
                }
                .pickerStyle(.inline)
            } label: {
                Label(context.text(plate), systemImage: "square.3.layers.3d")
            }
            .buttonStyle(.glass)
            .accessibilityIdentifier(context.id("plate"))
        }
    }
}

/// Toggle chips in glass: each switches something the canvas shows, and looks selected
/// while it's on. Icon-only ones keep a label for VoiceOver (rule 43).
private struct GlassToggleChips: View {
    let context: EntryContext
    @State private var grid = true
    @State private var volume = false
    @State private var labels = true
    @State private var travel = false
    @State private var seams = true

    var body: some View {
        VStack(spacing: Tokens.Spacing.l) {
            // Chips that don't fit go to the next line whole, so a label never breaks mid-word.
            FlowLayout(spacing: Tokens.Spacing.s) {
                chip(context.text("Grid"), "grid", $grid)
                chip(context.text("Build volume"), "cube.transparent", $volume)
                chip(context.text("Labels"), "tag", $labels)
            }
            HStack(spacing: Tokens.Spacing.s) {
                chip(context.text("Travel moves"), "point.topleft.down.to.point.bottomright.curvepath", $travel, iconOnly: true)
                chip(context.text("Seams"), "smallcircle.filled.circle", $seams, iconOnly: true)
            }
            .buttonBorderShape(.circle)
        }
        .buttonStyle(.glass)
    }

    private func chip(_ title: String, _ symbol: String, _ isOn: Binding<Bool>, iconOnly: Bool = false) -> some View {
        Toggle(isOn: isOn) {
            if iconOnly {
                Label(title, systemImage: symbol).labelStyle(.iconOnly)
            } else {
                Label(title, systemImage: symbol)
            }
        }
        .toggleStyle(.button)
        .controlSize(.large)
        .accessibilityIdentifier(context.id("chip-\(symbol)"))
    }
}

private enum GlassControlSize: String, CaseIterable, Identifiable {
    case mini, small, regular, large, extraLarge
    var id: String { rawValue }

    var controlSize: ControlSize {
        switch self {
        case .mini: .mini
        case .small: .small
        case .regular: .regular
        case .large: .large
        case .extraLarge: .extraLarge
        }
    }
}

/// The plate's floating tools: one glass capsule of tools, one of history, and the prominent
/// Slice, in one container so the three read as one surface. The tool's hint is words over the
/// plate, so it sits on a dark scrim (rule 33).
private struct GlassToolPalette: View {
    let context: EntryContext
    @State private var tool: PlateTool = .move
    @State private var undoCount = 2
    @Namespace private var selection
    @Namespace private var glass

    private var horizontal: Bool { context.choice("axis") == "Horizontal" }

    var body: some View {
        let stack = horizontal ? AnyLayout(HStackLayout(spacing: Tokens.Spacing.m))
            : AnyLayout(VStackLayout(spacing: Tokens.Spacing.m))
        let outer = horizontal ? AnyLayout(VStackLayout(spacing: Tokens.Spacing.l))
            : AnyLayout(HStackLayout(alignment: .center, spacing: Tokens.Spacing.xl))
        let group = horizontal ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))

        GlassEffectContainer(spacing: Tokens.Spacing.m) {
            outer {
                stack {
                    // Each button has interactive glass of its own, so it answers its own touch,
                    // and each group's glass unites into one capsule. A union draws its shape over
                    // the group's bounds, so each piece is a capsule, a circle on its own.
                    group {
                        ForEach(PlateTool.allCases) { item in
                            toolButton(item)
                                .glassEffect(.regular.interactive(), in: .capsule)
                                .glassEffectUnion(id: "tools", namespace: glass)
                        }
                    }
                    // Icon-only glass keeps its size, as iOS's own bars do; a long press shows the
                    // large content viewer (SWIFTUI-84).
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)

                    group {
                        historyButton(context.text("Undo"), systemImage: "arrow.uturn.backward", enabled: undoCount > 0) {
                            undoCount -= 1
                        }
                        .glassEffect(.regular.interactive(), in: .capsule)
                        .glassEffectUnion(id: "history", namespace: glass)
                        historyButton(context.text("Redo"), systemImage: "arrow.uturn.forward", enabled: undoCount < 2) {
                            undoCount += 1
                        }
                        .glassEffect(.regular.interactive(), in: .capsule)
                        .glassEffectUnion(id: "history", namespace: glass)
                    }
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                }

                VStack(spacing: Tokens.Spacing.m) {
                    Label(context.text(tool.hint), systemImage: tool.systemImage)
                        .font(.subheadline.weight(.semibold))
                        .contentTransition(.opacity)
                        .padding(.horizontal, Tokens.Spacing.l)
                        .padding(.vertical, Tokens.Spacing.s)
                        .mediaScrim()
                        .accessibilityIdentifier(context.id("hint"))
                    GlassSliceButton(context: context)
                        .controlSize(.large)
                        .accessibilityIdentifier(context.id("slice"))
                }
            }
        }
        .paced(.forge(), value: tool, moves: true)
    }

    private func toolButton(_ item: PlateTool) -> some View {
        let selected = item == tool
        return Button {
            tool = item
        } label: {
            PaletteSymbol(systemImage: item.systemImage, selected: selected)
                .background {
                    if selected {
                        Circle()
                            .fill(.tint.opacity(0.2))
                            .matchedGeometryEffect(id: "selection", in: selection)
                    }
                }
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .padding(Tokens.Spacing.xxs)
        .accessibilityLabel(Text(context.text(item.name)))
        .accessibilityShowsLargeContentViewer { Label(context.text(item.name), systemImage: item.systemImage) }
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier(context.id("tool-\(item.rawValue)"))
    }

    private func historyButton(_ title: String, systemImage: String, enabled: Bool,
                               action: @escaping () -> Void) -> some View {
        Button(action: action) {
            PaletteSymbol(systemImage: systemImage, selected: false)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .padding(Tokens.Spacing.xxs)
        .disabled(!enabled)
        .accessibilityLabel(Text(title))
        .accessibilityShowsLargeContentViewer { Label(title, systemImage: systemImage) }
        .accessibilityIdentifier(context.id(systemImage.hasSuffix("backward") ? "undo" : "redo"))
    }
}

/// A palette button's symbol. Glass keeps whatever foreground it's given, so the system's
/// dimming can't reach it: the symbol reads `isEnabled` and dims to the secondary level itself,
/// as the kit's `GlassToolPalette` does.
private struct PaletteSymbol: View {
    let systemImage: String
    let selected: Bool
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Image(systemName: systemImage)
            .font(.title3)
            .frame(width: Tokens.Size.hitTarget, height: Tokens.Size.hitTarget)
            .foregroundStyle(!isEnabled ? AnyShapeStyle(.secondary) : selected ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
    }
}

private enum PlateTool: String, CaseIterable, Identifiable {
    case move, rotate, scale, cut
    var id: String { rawValue }

    var name: String {
        switch self {
        case .move: "Move"
        case .rotate: "Rotate"
        case .scale: "Scale"
        case .cut: "Cut"
        }
    }

    var hint: String {
        switch self {
        case .move: "Move · snaps to 1 mm"
        case .rotate: "Rotate · snaps to 15°"
        case .scale: "Scale · 100 %"
        case .cut: "Cut · at 12.4 mm"
        }
    }

    var systemImage: String {
        switch self {
        case .move: "arrow.up.and.down.and.arrow.left.and.right"
        case .rotate: "arrow.trianglehead.2.clockwise.rotate.90"
        case .scale: "arrow.up.left.and.arrow.down.right"
        case .cut: "scissors"
        }
    }
}

// MARK: - glassEffect

private struct GlassEffectStage: View {
    let context: EntryContext
    @Environment(\.tintColor) private var tintColor
    @State private var paused = false
    @State private var lightOn = true
    @State private var watching = false
    @State private var glassOn = false

    private var printer: Samples.Printer { Samples.printers[0] }
    private var isCircle: Bool { context.choice("shape") == "Circle" }

    private var glass: Glass {
        switch context.variant {
        case "clear": .clear
        case "tinted", "tinted-all": .regular.tint(tint)
        case "interactive": .regular.interactive()
        case "identity": glassOn ? .regular.interactive() : .identity
        default: .regular
        }
    }

    /// The pieces beside the status. Only the one primary piece is tinted: "refrain from adding
    /// color to the background of multiple controls" (HIG Color). The Don't variant tints them all.
    private var pieceGlass: Glass {
        context.variant == "tinted" ? .regular : glass
    }

    private var tinted: Bool { context.variant == "tinted" || context.variant == "tinted-all" }

    private var tint: Color {
        switch context.choice("tint") {
        case "Printing": Color(Tokens.Color.Printer.printing)
        case "Heating": Color(Tokens.Color.Printer.heating)
        default: tintColor
        }
    }

    private var shape: AnyShape {
        switch context.choice("shape") {
        case "Circle": AnyShape(.circle)
        case "Rounded rectangle": AnyShape(.rect(cornerRadius: Tokens.Radius.xl))
        case "Concentric": AnyShape(ConcentricRectangle(corners: .concentric(minimum: .fixed(Tokens.Radius.l)), isUniform: true))
        default: AnyShape(.capsule)
        }
    }

    var body: some View {
        GlassEffectContainer(spacing: Tokens.Spacing.m) {
            VStack(spacing: Tokens.Spacing.l) {
                Button { paused.toggle() } label: { status }
                    .buttonStyle(.plain)
                    .glassEffect(glass, in: shape)
                    .accessibilityIdentifier(context.id("status"))

                // Side by side while their words fit on one line; stacked when they don't.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: Tokens.Spacing.m) { pieces }
                    VStack(spacing: Tokens.Spacing.m) { pieces }
                }

                if context.variant == "identity" {
                    Toggle(isOn: $glassOn) {
                        Label(context.text(glassOn ? "Glass on" : "Glass off"), systemImage: glassOn ? "drop.fill" : "drop")
                    }
                    .toggleStyle(.button)
                    .buttonStyle(.glass)
                    .contentTransition(.symbolEffect(.replace))
                    .accessibilityIdentifier(context.id("glass-on"))
                }
            }
        }
        .disabled(context.state == .disabled)
        .paced(.forge(), value: paused)
        .paced(.forge(), value: glassOn)
    }

    @ViewBuilder private var pieces: some View {
        // A no-break space keeps the number with its unit when the words wrap.
        piece(context.text("Nozzle 215\u{00A0}°C"), systemImage: "flame.fill", on: true) {}
            .accessibilityIdentifier(context.id("nozzle"))
        switchPiece(context.text(lightOn ? "Light on" : "Light off"), name: context.text("Light"),
                    systemImage: lightOn ? "lightbulb.fill" : "lightbulb", isOn: $lightOn)
            .accessibilityIdentifier(context.id("light"))
        switchPiece(context.text("Camera"), name: context.text("Camera"),
                    systemImage: watching ? "video.fill" : "video", isOn: $watching)
            .accessibilityIdentifier(context.id("camera"))
    }

    private var status: some View {
        HStack(spacing: Tokens.Spacing.m) {
            Image(systemName: paused ? "pause.fill" : printer.systemImage)
                .font(.title2)
                .contentTransition(.symbolEffect(.replace))
            if !isCircle {
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                    Text(context.text(printer.name, long: "\(printer.name) in the workshop"))
                        .font(.headline)
                    // On tinted glass the secondary level falls short of 4.5:1, so the line stays primary.
                    Text(context.text(paused ? "Paused · 42 %" : "Printing · 42 %"))
                        .font(.subheadline)
                        .foregroundStyle(tinted ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
                        .monospacedDigit()
                }
            }
        }
        .padding(isCircle ? Tokens.Spacing.l : Tokens.Spacing.m)
        .padding(.horizontal, isCircle ? 0 : Tokens.Spacing.s)
        .contentShape(shape)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(context.text(printer.name)))
        .accessibilityValue(Text(context.text(paused ? "Paused · 42 %" : "Printing · 42 %")))
    }

    /// An on/off piece: a glass button that tells VoiceOver it's a toggle, with its state, under
    /// a name that doesn't change.
    private func switchPiece(_ title: String, name: String, systemImage: String, isOn: Binding<Bool>) -> some View {
        piece(title, accessibilityName: name, systemImage: systemImage, on: isOn.wrappedValue) { isOn.wrappedValue.toggle() }
            .accessibilityAddTraits(.isToggle)
            .accessibilityValue(Text(context.text(isOn.wrappedValue ? "On" : "Off")))
    }

    private func piece(_ title: String, accessibilityName: String? = nil, systemImage: String, on: Bool,
                       action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Group {
                if isCircle {
                    Image(systemName: systemImage)
                        .frame(width: Tokens.Size.hitTarget, height: Tokens.Size.hitTarget)
                } else {
                    Label(title, systemImage: systemImage)
                        .padding(.horizontal, Tokens.Spacing.m)
                        .frame(minHeight: Tokens.Size.hitTarget)
                }
            }
            .font(.subheadline.weight(.semibold))
            .symbolRenderingMode(on ? .multicolor : .monochrome)
            .contentTransition(.symbolEffect(.replace))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .glassEffect(pieceGlass, in: shape)
        .accessibilityLabel(Text(accessibilityName ?? title))
    }
}

// MARK: - Containers and morphing

private struct GlassMorphingStage: View {
    let context: EntryContext

    var body: some View {
        switch context.variant {
        case "merge": GlassMergeSample(context: context)
        case "union": GlassUnionSample(context: context)
        case "steps": GlassStepsSample(context: context)
        default: GlassExpandSample(context: context)
        }
    }
}

/// Wraps content in a `GlassEffectContainer` when the In a Container control is on, so the
/// difference shows: outside one, glass never blends or morphs.
private struct MaybeGlassContainer<Content: View>: View {
    let contained: Bool
    let spacing: CGFloat
    @ViewBuilder let content: Content

    var body: some View {
        if contained {
            GlassEffectContainer(spacing: spacing) { content }
        } else {
            content
        }
    }
}

private struct GlassExpandSample: View {
    let context: EntryContext
    @State private var expanded = false
    @Environment(\.presentsOnAppear) private var presentsOnAppear
    @Environment(\.isGalleryThumbnail) private var isThumbnail
    @Namespace private var namespace

    private var transition: GlassEffectTransition {
        context.choice("transition") == "Materialize" ? .materialize : .matchedGeometry
    }

    var body: some View {
        VStack(spacing: Tokens.Spacing.xl) {
            MaybeGlassContainer(contained: context.flag("container"), spacing: Tokens.Spacing.m) {
                HStack(spacing: Tokens.Spacing.s) {
                    if expanded {
                        ForEach(PlateTool.allCases) { tool in
                            Button {} label: {
                                Image(systemName: tool.systemImage)
                                    .font(.title3)
                                    .frame(width: Tokens.Size.hitTarget, height: Tokens.Size.hitTarget)
                            }
                            .buttonStyle(.plain)
                            .glassEffect(.regular.interactive(), in: .circle)
                            .glassEffectID(tool.id, in: namespace)
                            .glassEffectTransition(transition)
                            .accessibilityLabel(Text(context.text(tool.name)))
                            .accessibilityShowsLargeContentViewer { Label(context.text(tool.name), systemImage: tool.systemImage) }
                            .accessibilityIdentifier(context.id("tool-\(tool.rawValue)"))
                        }
                    }
                    Button {
                        expanded.toggle()
                    } label: {
                        Image(systemName: expanded ? "xmark" : "wrench.and.screwdriver.fill")
                            .font(.title3)
                            .contentTransition(.symbolEffect(.replace))
                            .frame(width: Tokens.Size.hitTarget, height: Tokens.Size.hitTarget)
                    }
                    .buttonStyle(.plain)
                    .glassEffect(.regular.interactive(), in: .circle)
                    .glassEffectID("toggle", in: namespace)
                    .accessibilityLabel(Text(context.text(expanded ? "Hide tools" : "Show tools")))
                    .accessibilityShowsLargeContentViewer {
                        Label(context.text(expanded ? "Hide tools" : "Show tools"),
                              systemImage: expanded ? "xmark" : "wrench.and.screwdriver.fill")
                    }
                    .accessibilityIdentifier(context.id("toggle"))
                }
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            }
            if expanded {
                Text(context.text("Pick a tool, then drag on the plate.", long: "Pick a tool, then drag on the plate to move, turn or resize the model."))
                    .font(.subheadline)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, Tokens.Spacing.l)
                    .padding(.vertical, Tokens.Spacing.s)
                    .mediaScrim()
                    .transition(.opacity)
            }
        }
        .paced(.forge(duration: Tokens.Motion.Duration.slow), value: expanded, moves: true)
        .onAppear { if isThumbnail { expanded = true } }
        .task {
            // The stage opens collapsed and expands a moment later, so the morph is the first thing seen.
            guard presentsOnAppear, !expanded else { return }
            try? await Task.sleep(for: .milliseconds(400))
            expanded = true
        }
    }
}

private struct GlassMergeSample: View {
    let context: EntryContext
    @State private var distance: Double = 0.75
    @Environment(\.isGalleryThumbnail) private var isThumbnail

    private let pieces: [(String, String)] = [
        ("thermometer.medium", "Nozzle"), ("printer.fill", "Printer"), ("fan.fill", "Fan"),
    ]

    var body: some View {
        VStack(spacing: Tokens.Spacing.xl) {
            MaybeGlassContainer(contained: context.flag("container"), spacing: Tokens.Spacing.xl) {
                HStack(spacing: Tokens.Spacing.xxxl * distance - Tokens.Spacing.l) {
                    ForEach(pieces, id: \.0) { symbol, name in
                        Image(systemName: symbol)
                            .font(.title2)
                            .frame(width: Tokens.Size.hitTarget * 1.4, height: Tokens.Size.hitTarget * 1.4)
                            .glassEffect(.regular.interactive(), in: .circle)
                            .accessibilityLabel(Text(context.text(name)))
                    }
                }
            }
            .accessibilityIdentifier(context.id("shapes"))

            VStack(spacing: Tokens.Spacing.s) {
                Slider(value: $distance, in: 0...1) {
                    Text(context.text("Distance"))
                } minimumValueLabel: {
                    Image(systemName: "circle.circle")
                } maximumValueLabel: {
                    Image(systemName: "circle.grid.2x1")
                }
                .accessibilityIdentifier(context.id("distance"))
                Button(context.text(distance < 0.3 ? "Pull apart" : "Bring together")) {
                    distance = distance < 0.3 ? 1 : 0
                }
                .buttonStyle(.glass)
                .accessibilityIdentifier(context.id("bring"))
            }
            .frame(maxWidth: Tokens.Size.inspectorWidth)
            .opacity(isThumbnail ? 0 : 1)
        }
        .paced(.forge(duration: Tokens.Motion.Duration.slow), value: distance < 0.3, moves: true)
    }
}

private struct GlassUnionSample: View {
    let context: EntryContext
    @State private var zoom = 3
    @Namespace private var namespace

    private var unionID: String? { context.flag("union") ? "zoom" : nil }

    var body: some View {
        MaybeGlassContainer(contained: context.flag("container"), spacing: Tokens.Spacing.m) {
            VStack(spacing: Tokens.Spacing.l) {
                Text(context.text("Zoom \(zoom)×"))
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .contentTransition(.numericText(value: Double(zoom)))
                    .padding(.horizontal, Tokens.Spacing.l)
                    .padding(.vertical, Tokens.Spacing.s)
                    .glassEffect(.clear, in: .capsule)
                HStack(spacing: Tokens.Spacing.s) {
                    zoomButton(context.text("Zoom out"), systemImage: "minus.magnifyingglass") { zoom = max(1, zoom - 1) }
                        .accessibilityIdentifier(context.id("zoom-out"))
                    zoomButton(context.text("Zoom in"), systemImage: "plus.magnifyingglass") { zoom = min(9, zoom + 1) }
                        .accessibilityIdentifier(context.id("zoom-in"))
                    Spacer().frame(width: Tokens.Spacing.m)
                    Button(context.text("Reset view"), systemImage: "scope") { zoom = 3 }
                        .labelStyle(.iconOnly)
                        .font(.title3)
                        .frame(width: Tokens.Size.hitTarget, height: Tokens.Size.hitTarget)
                        .buttonStyle(.plain)
                        .glassEffect(.regular.interactive(), in: .circle)
                        .accessibilityIdentifier(context.id("reset"))
                }
            }
        }
        .paced(.forge(), value: zoom)
    }

    private func zoomButton(_ title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(title, systemImage: systemImage, action: action)
            .labelStyle(.iconOnly)
            .font(.title3)
            .frame(width: Tokens.Size.hitTarget, height: Tokens.Size.hitTarget)
            .buttonStyle(.plain)
            .glassEffect(.regular.interactive(), in: .capsule)
            .glassEffectUnion(id: unionID, namespace: namespace)
    }
}

/// One action that becomes three as a task moves on, the way the scan screen's controls do:
/// Continue morphs into Start Capturing, which splits into Review, Flip and Finish.
private struct GlassStepsSample: View {
    let context: EntryContext
    @State private var step = 0
    @Namespace private var namespace

    private var transition: GlassEffectTransition {
        context.choice("transition") == "Materialize" ? .materialize : .matchedGeometry
    }

    var body: some View {
        VStack(spacing: Tokens.Spacing.xl) {
            Text(context.text(["Ready to scan", "Object found", "Pass 1 complete"][step]))
                .font(.subheadline.weight(.semibold))
                .contentTransition(.opacity)
                .padding(.horizontal, Tokens.Spacing.l)
                .padding(.vertical, Tokens.Spacing.s)
                .mediaScrim()
            MaybeGlassContainer(contained: context.flag("container"), spacing: Tokens.Spacing.m) {
                HStack(spacing: Tokens.Spacing.s) {
                    switch step {
                    case 0:
                        stepButton("Continue", id: "primary", prominent: true) { step = 1 }
                    case 1:
                        stepButton("Start Capturing", id: "primary", prominent: true) { step = 2 }
                    default:
                        stepButton("Review", id: "review", prominent: false) {}
                        stepButton("Flip", id: "flip", prominent: false) { step = 1 }
                        stepButton("Finish", id: "primary", prominent: true) { step = 0 }
                    }
                }
            }
        }
        .paced(.forge(duration: Tokens.Motion.Duration.slow), value: step, moves: true)
        .sensoryFeedback(.success, trigger: step) { _, new in new == 2 }
    }

    private func stepButton(_ title: String, id: String, prominent: Bool, action: @escaping () -> Void) -> some View {
        Group {
            if prominent {
                Button(context.text(title), action: action).buttonStyle(.glassProminent).tint(.accentFill)
            } else {
                Button(context.text(title), action: action).buttonStyle(.glass)
            }
        }
        .controlSize(.large)
        .glassEffectID(id, in: namespace)
        .glassEffectTransition(transition)
        .accessibilityIdentifier(context.id("step-\(id)"))
    }
}

// MARK: - Background extension

private struct BackgroundExtensionStage: View {
    let context: EntryContext
    @State private var compactColumn: NavigationSplitViewColumn = .detail

    var body: some View {
        switch context.variant {
        case "sidebar":
            NavigationSplitView(preferredCompactColumn: $compactColumn) {
                List(Samples.models) { model in
                    Label(context.text(model.name), systemImage: model.systemImage)
                }
                .navigationTitle(Text(context.text("Library")))
            } detail: {
                ModelHeroPage(context: context)
            }
        case "edge-effect":
            NavigationStack { EdgeEffectPage(context: context) }
        case "bottom-bar":
            NavigationStack { ModelHeroPage(context: context, printBar: true) }
        default:
            NavigationStack { ModelHeroPage(context: context) }
        }
    }
}

private extension EntryContext {
    var edgeStyle: ScrollEdgeEffectStyle { choice("edge") == "Hard" ? .hard : .soft }
}

/// A model page: the hero art at the top runs on under the bar, the details are solid.
private struct ModelHeroPage: View {
    let context: EntryContext
    var printBar = false
    private var model: Samples.Model { Samples.models[0] }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
                GlassHeroArt(systemImage: model.systemImage)
                    .backgroundExtensionEffect(isEnabled: context.flag("extend"))
                    .accessibilityIdentifier(context.id("hero"))
                VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                    Text(context.text(model.name, long: "\(model.name), the classic test boat"))
                        .font(.title2.bold())
                    Text(context.text("\(model.author) · \(model.license)"))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text(context.text("A small boat with overhangs, bridges and fine text: a quick check of a printer's tuning.",
                                      long: "A small boat with overhangs, bridges, fine text and a chimney: a quick check of a printer's tuning, retraction and cooling, printed in under an hour."))
                        .font(.body)
                        .padding(.top, Tokens.Spacing.xs)
                }
                .padding(.horizontal, Tokens.Spacing.l)
                VStack(spacing: 0) {
                    ForEach(["benchy.3mf", "benchy-0.12mm.gcode", "benchy.stl"], id: \.self) { file in
                        HStack {
                            Label(context.text(file), systemImage: "doc")
                            Spacer()
                            Image(systemName: "chevron.forward").foregroundStyle(.tertiary)
                        }
                        .padding(Tokens.Spacing.m)
                        if file != "benchy.stl" { Divider().padding(.leading, Tokens.Spacing.m) }
                    }
                }
                .inCard(padding: 0, cornerRadius: Tokens.Radius.l)
                .padding(.horizontal, Tokens.Spacing.l)
            }
            .padding(.bottom, Tokens.Spacing.xl)
            .redacted(reason: context.state == .loading ? .placeholder : [])
        }
        // The page starts under the bar, so at rest the hero already runs behind it.
        .ignoresSafeArea(edges: .top)
        .background(Backdrop.groupedBackground)
        .scrollEdgeEffectStyle(context.edgeStyle, for: .top)
        .scrollEdgeEffectStyle(context.edgeStyle, for: .bottom)
        .safeAreaBar(edge: .bottom) {
            if printBar { PrintBar(context: context, model: model) }
        }
        .navigationTitle(Text(context.text(model.name)))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button(context.text("Save"), systemImage: "bookmark") {}
                    .accessibilityIdentifier(context.id("save"))
                Button(context.text("Share"), systemImage: "square.and.arrow.up") {}
                    .accessibilityIdentifier(context.id("share"))
            }
        }
    }
}

/// Our own bottom bar: the slice's summary and Print. In a safe-area bar, content scrolls under
/// it behind the edge effect, as it does under a toolbar.
private struct PrintBar: View {
    let context: EntryContext
    let model: Samples.Model

    var body: some View {
        HStack(spacing: Tokens.Spacing.m) {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(context.text("Ready to print", long: "Sliced and ready to print")).font(.headline)
                Text(context.text("\(model.minutes) min · \(model.grams) g \(model.material)"))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            Spacer(minLength: Tokens.Spacing.s)
            Button(context.text("Print"), systemImage: "printer.fill") {}
                .buttonStyle(.glassProminent).tint(.accentFill)
                .controlSize(.large)
                .disabled(context.state == .loading)
                .accessibilityIdentifier(context.id("print"))
        }
        .padding(.horizontal, Tokens.Spacing.l)
        .padding(.vertical, Tokens.Spacing.s)
        .redacted(reason: context.state == .loading ? .placeholder : [])
    }
}

/// A long list of colorful rows under the bar, scrolled so they sit under it: the edge effect
/// has something to fade.
private struct EdgeEffectPage: View {
    let context: EntryContext

    var body: some View {
        ScrollView {
            LazyVStack(spacing: Tokens.Spacing.s) {
                ForEach(0..<24, id: \.self) { index in
                    let model = Samples.models[index % Samples.models.count]
                    HStack(spacing: Tokens.Spacing.m) {
                        IconTile(systemImage: model.systemImage, color: model.color)
                        VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                            Text(context.text(model.name)).font(.headline)
                            Text(context.text("\(model.material) · \(model.grams) g")).font(.subheadline).foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .inCard(padding: Tokens.Spacing.m, cornerRadius: Tokens.Radius.l)
                    .id(index)
                }
            }
            .padding(.horizontal, Tokens.Spacing.l)
        }
        .defaultScrollAnchor(.center)
        .background(Backdrop.groupedBackground)
        .scrollEdgeEffectStyle(context.edgeStyle, for: .top)
        .navigationTitle(Text(context.text("Library")))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(context.text("Add"), systemImage: "plus") {}
                    .accessibilityIdentifier(context.id("add"))
            }
        }
        .accessibilityIdentifier(context.id("list"))
    }
}
