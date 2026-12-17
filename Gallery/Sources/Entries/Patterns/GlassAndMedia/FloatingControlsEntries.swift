// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension GlassMediaPatternEntries {
    static let floatingGlassControls = GalleryEntry(
        id: "kit.floating-glass-controls", name: "Floating Glass Controls",
        summary: "Glass tools floating over full-bleed content: a palette, grouped buttons, a tool strip, controls that appear.",
        group: .glassAndOverlays, layer: .pattern, status: .needsReview,
        variants: [Variant("palette", "Tool Palette", note: "Drag the grabber across the canvas to dock the palette on the other side."),
                   Variant("groups", "Grouped Buttons"),
                   Variant("strip", "Bottom Tool Strip", note: "Each tool brings its own options, which grow out of the strip."),
                   Variant("appear", "Controls That Appear", note: "Tap the part, or Select, and its actions grow out of the button.")],
        states: [.full, .loading, .disabled],
        controls: [.choice("content", "Over", CanvasContent.names),
                   .choice("dock", "Palette side", ["Leading", "Trailing"]),
                   .toggle("selected", "A part selected", true)],
        rules: [1, 7, 33, 38, 39, 43, 45],
        builtFrom: ["GlassEffectContainer", ".glassEffect(.regular.interactive(), in:)", ".glassEffectID(_:in:)",
                    ".buttonStyle(.glassProminent)", "GlassToolPalette", "GlassButtonGroup", ".sensoryFeedback(.selection, trigger:)",
                    ".matchedGeometryEffect"],
        usedIn: ["The plate", "The model viewer", "Capture"],
        whenToUse: "Over a canvas, a camera or a photo that fills the screen: the tools float in glass at the edges and the content runs under them. A palette for picking one tool, groups for related actions (undo and redo, zoom, the view), a strip at the bottom when the tools have options, and controls that appear only when there's something for them to act on.",
        whenNotToUse: "On a page of solid content (lists, forms, cards): use the toolbar. Never glass on the content itself, and never more than one palette; actions that need words go in a menu or a sheet.",
        motion: "Glass shapes in one container melt together and apart: the selected tool's disc slides between tools, options grow out of the strip, and a selection's actions grow out of Select (glassEffectID). The palette slides to its new side. With Reduce Motion they appear and move at once.",
        snippet: """
        canvas
            .overlay(alignment: .leading) {
                GlassToolPalette(selection: $tool, dock: $dock) {
                    Label("Move", systemImage: "arrow.up.and.down.and.arrow.left.and.right").tag(Tool.move)
                    Label("Rotate", systemImage: "rotate.3d").tag(Tool.rotate)
                }
                .padding()
            }
            .overlay(alignment: .topTrailing) {
                GlassButtonGroup {
                    Button("Undo", systemImage: "arrow.uturn.backward") { undo() }
                    Button("Redo", systemImage: "arrow.uturn.forward") { redo() }
                }
            }
        """,
        stage: .inline(minHeight: 480), backdrop: .grouped,
        added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        FloatingGlassControlsStage(context: context)
    }

    static let floatingModeSwitch = GalleryEntry(
        id: "kit.floating-mode-switch", name: "Floating Mode Switch",
        summary: "A segmented control floating in glass over a canvas: Arrange, Paint, Preview, with a swipe to switch.",
        group: .glassAndOverlays, layer: .pattern, status: .needsReview,
        variants: [Variant("plate", "Plate Modes"), Variant("symbols", "Symbols Only"), Variant("viewer", "Model Viewer")],
        states: [.full, .disabled],
        controls: [.textLength, .toggle("swipe", "Swipe to switch", true), .choice("position", "Position", ["Top", "Bottom"])],
        rules: [1, 7, 33, 38, 39, 42, 43],
        builtFrom: ["Picker", ".pickerStyle(.segmented)", ".glassEffect(.regular, in: .capsule)", "FloatingModeSwitch",
                    ".swipesBetweenModes(_:selection:)", ".sensoryFeedback(.selection, trigger:)", ".transition(.opacity)"],
        usedIn: ["The plate (Arrange, Paint, Preview)", "The model viewer"],
        whenToUse: "Two to four modes of one canvas, where switching changes what the canvas shows and which tools float over it. A horizontal swipe on the canvas does the same, as Camera's mode strip does.",
        whenNotToUse: "Switching pages (use tabs or the horizontal menu), or more than four modes. Words and symbols where there's room; symbols alone only in a compact width, and never for a mode people meet for the first time.",
        motion: "The segment's highlight slides as iOS draws it, and the canvas cross-fades to the new mode with a selection haptic. A first-run hint shows the swipe until it's used. With Reduce Motion the canvas changes at once.",
        snippet: """
        canvas
            .swipesBetweenModes(Mode.allCases, selection: $mode)
            .overlay(alignment: .top) {
                FloatingModeSwitch(Text("Mode"), selection: $mode) {
                    Label("Arrange", systemImage: "square.on.square.dashed").tag(Mode.arrange)
                    Label("Paint", systemImage: "paintbrush.pointed").tag(Mode.paint)
                    Label("Preview", systemImage: "square.3.layers.3d.down.right").tag(Mode.preview)
                }
                .padding()
            }
        """,
        stage: .inline(minHeight: 460), backdrop: .grouped,
        added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        FloatingModeSwitchStage(context: context)
    }

    static let layerScrubber = GalleryEntry(
        id: "kit.layer-scrubber", name: "Layer Scrubber",
        summary: "A slider with ticks over the G-code preview, with a value bubble, step buttons and Play.",
        group: .glassAndOverlays, layer: .pattern, status: .needsReview,
        variants: [Variant("play", "With Play"),
                   Variant("changes", "Filament Changes", note: "Ticks and a haptic at each filament change; the legend names each section."),
                   Variant("steps", "Steps Only")],
        states: [.full, .loading, .disabled],
        controls: [.count("layers", "Layers", 20...800, initial: 300), .toggle("playing", "Playing"),
                   .choice("marks", "Marks", ["None", "Pause", "Filament changes"])],
        rules: [1, 33, 35, 39, 40, 42, 43, 44],
        builtFrom: ["Slider(value:in:step:label:tick:onEditingChanged:)", "SliderTick", ".glassEffect(.regular, in:)",
                    ".contentTransition(.numericText(value:))", ".sensoryFeedback(.selection, trigger:)",
                    ".accessibilityValue(_:)", "LayerScrubber", "LayerPreview"],
        usedIn: ["The G-code preview", "A print's page (layers so far)"],
        whenToUse: "Moving through a G-code preview a layer at a time: drag for speed, the step buttons for one layer, Play to watch it build. Ticks mark round numbers and the layers where something happens (a pause, a filament change).",
        whenNotToUse: "Any setting (use a slider in a form, or Number Entry), or time in a video (use the thumbnail scrubber).",
        motion: "The bubble grows out of the thumb while you drag or play and its number rolls; a light tick at each mark and each round number. With Reduce Motion the bubble appears without growing, and Play still steps through the layers.",
        snippet: """
        LayerScrubber(layer: $layer, layers: 300, marks: [100, 200], isPlaying: $playing) { layer in
            Text("Layer \\(layer) · \\(height(layer))")
        }
        """,
        stage: .inline(minHeight: 500), backdrop: .grouped,
        added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        LayerScrubberStage(context: context)
    }

    static let transformHandles = GalleryEntry(
        id: "kit.transform-handles", name: "Transform Handles",
        summary: "Move, turn and scale a part on the plate by its handles, snapping to the grid, 15° and 5%.",
        group: .glassAndOverlays, layer: .pattern, status: .needsReview,
        variants: [Variant("all", "Move, Turn and Scale"), Variant("palette", "With the Tool Palette"),
                   Variant("buttons", "With Nudge Buttons", note: "The same moves as buttons: what VoiceOver's actions do, and a way without dragging.")],
        states: [.full, .disabled],
        controls: [.toggle("snapping", "Snapping", true), .choice("grid", "Grid", ["5 mm", "10 mm", "20 mm"], initial: "10 mm"),
                   .toggle("second", "Second part", true)],
        rules: [33, 38, 39, 42, 43, 45],
        builtFrom: ["TransformHandles", "BuildPlate", "PlateProjection", "DragGesture", ".glassEffect(.regular.interactive(), in: .circle)",
                    ".sensoryFeedback(.selection, trigger:)", ".accessibilityAction(named:)", "GlassButtonGroup"],
        usedIn: ["The plate (Arrange)"],
        whenToUse: "Placing a selected part by hand: drag its middle to move it, the knob on its ring to turn it, the corner to scale it. Snapping is on by default, with a tick at each step; the readout says where it is while you drag.",
        whenNotToUse: "Exact numbers (use the inspector's Number Entry), or several parts at once (later). Never without the actions: VoiceOver and the nudge buttons do every move.",
        motion: "The handle you hold grows and fills with the tint; the ring shows its 15° ticks while you turn; the readout fades in and out. A selection tick at each snapped step. With Reduce Motion nothing grows, and the ticks and readout still show.",
        snippet: """
        ZStack {
            BuildPlate(parts: parts, selection: part.id)
            TransformHandles(part: $part) { part, tool in
                Text("X \\(part.center.x, format: .number) · Y \\(part.center.y, format: .number) mm")
            }
        }
        """,
        stage: .inline(minHeight: 500), backdrop: .grouped,
        added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        TransformHandlesStage(context: context)
    }

    static let canvasEditor = GalleryEntry(
        id: "kit.canvas-editor", name: "Canvas Editor",
        summary: "An editor that covers the tab bar: the plate full screen, zooming from its row, with glass controls, a sheet or an inspector.",
        group: .glassAndOverlays, layer: .pattern, status: .needsReview,
        variants: [Variant("takeover", "Editor Takes the Bottom"),
                   Variant("sheet", "Detent Sheet", note: "The objects sheet stays up at its smallest detent; the plate stays touchable behind it up to medium. While it covers the bottom bar, the mode switch and Slice move into the sheet's own bar, and the view controls step aside while it's raised past its smallest detent, as Maps' do."),
                   Variant("inspector", "Inspector", note: "A column on the trailing side in a regular width, a sheet in a compact one.")],
        states: [.full, .empty, .loading],
        controls: [.textLength, .toggle("slice", "Slice button", true)],
        rules: [1, 7, 15, 22, 23, 33, 38, 43],
        builtFrom: ["TabView", ".fullScreenCover(isPresented:)", "NavigationStack", ".zoomSource(id:in:)", ".zoomTransition(from:in:)",
                    "Button(role: .close)", "ToolbarItem(placement: .bottomBar)",
                    "ToolbarSpacer", "Picker(.segmented)", ".sheet", ".presentationDetents", ".presentationBackgroundInteraction",
                    ".interactiveDismissDisabled()", ".inspector(isPresented:)", "ContentUnavailableView", "GlassButtonGroup"],
        usedIn: ["The plate", "Measure", "The generators"],
        whenToUse: "An editor over a canvas: it opens as a full-screen cover that zooms out of the row that opened it, with its own navigation stack, so it takes the bottom from the tab bar (rule 7), and closes with an X. Its mode switch and main action sit in the bottom bar; view controls float in glass at the edge; the objects live in a detent sheet on iPhone or the inspector on iPad.",
        whenNotToUse: "A page you read rather than edit (a model's page floats its controls with no bar), or setup (a sheet with its own navigation, rule 8). Never a second sheet over the objects sheet (rule 15).",
        motion: "The editor zooms out of its row over the tab bar, and the X shrinks it back into the row, all iOS's own; the sheet rises to its smallest detent; the inspector slides in. With Reduce Motion the zoom is the system's cross-fade.",
        snippet: """
        Button { editsPlate = true } label: { Label("Plate 1", systemImage: "square.on.square.dashed") }
            .zoomSource(id: "plate", in: zoom)
        // …
        .fullScreenCover(isPresented: $editsPlate) {
            NavigationStack { PlateEditor() }
                .zoomTransition(from: "plate", in: zoom)
        }

        PlateEditor()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(role: .close) { dismiss() } }
                ToolbarItem(placement: .bottomBar) {
                    Picker("Mode", selection: $mode) { … }.pickerStyle(.segmented)
                }
                ToolbarSpacer(.flexible, placement: .bottomBar)
                ToolbarItem(placement: .bottomBar) {
                    Button("Slice", systemImage: "square.stack.3d.down.right") { slice() }
                        .buttonStyle(.glassProminent)
                }
            }
            .sheet(isPresented: .constant(true)) {
                ObjectsList()
                    .presentationDetents([.height(120), .medium, .large])
                    .presentationBackgroundInteraction(.enabled(upThrough: .medium))
                    .interactiveDismissDisabled()
            }
        """,
        stage: .screen, branchesAtRegularWidth: true,
        added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        CanvasEditorStage(context: context)
    }
}

// MARK: - Sample tools and modes

extension EntryContext {
    /// The plate's tools, in the order the palette shows them.
    var glassMediaPlateTools: [(id: String, title: String, systemImage: String)] {
        [("select", text("Select"), "cursorarrow"),
         ("move", text("Move"), TransformTool.move.systemImage),
         ("rotate", text("Rotate"), TransformTool.rotate.systemImage),
         ("scale", text("Scale"), TransformTool.scale.systemImage),
         ("cut", text("Cut"), "scissors")]
    }

    /// The plate's tools as a `GlassToolPalette`'s content: each a label tagged with its id.
    func glassMediaPlateToolLabels(where include: (String) -> Bool = { _ in true }) -> some View {
        ForEach(glassMediaPlateTools.filter { include($0.id) }, id: \.id) { tool in
            Label(tool.title, systemImage: tool.systemImage)
                .tag(tool.id)
                .help(tool.title)
        }
    }

    /// The options a tool brings to the tool strip.
    func glassMediaToolOptions(_ tool: String) -> [(id: String, title: String, systemImage: String)] {
        switch tool {
        case "move": [("center", text("Center"), "align.horizontal.center"), ("drop", text("Drop to Plate"), "arrow.down.to.line")]
        case "rotate": [("flat", text("Lay Flat"), "square.bottomhalf.filled"), ("quarter", text("Turn 90°"), "rotate.right")]
        case "scale": [("fit", text("Fit to Plate"), "arrow.up.left.and.arrow.down.right"), ("reset", text("Reset"), "arrow.counterclockwise")]
        case "cut": [("cut", text("Cut Here"), "scissors")]
        default: [("all", text("Select All"), "checklist")]
        }
    }
}

// MARK: - Floating glass controls

/// A circle of glass holding one action, for controls that morph in a container.
private struct GlassIconButton: View {
    let title: Text
    let systemImage: String
    var role: ButtonRole?
    let action: () -> Void

    var body: some View {
        Button(role: role, action: action) {
            Label { title } icon: { Image(systemName: systemImage) }
                .labelStyle(.iconOnly)
                .font(.body.weight(.medium))
                .foregroundStyle(role == .destructive ? AnyShapeStyle(Color.red) : AnyShapeStyle(ForegroundStyle()))
                .frame(width: Tokens.Size.hitTarget, height: Tokens.Size.hitTarget)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .help(title)
    }
}

private struct FloatingGlassControlsStage: View {
    let context: EntryContext
    @State private var tool = "move"
    @State private var dock: HorizontalEdge
    @State private var selected: Bool
    @State private var flat = false
    @State private var zoom = 1.0
    @State private var undoCount = 2
    @Namespace private var glass

    init(context: EntryContext) {
        self.context = context
        _dock = State(initialValue: context.choice("dock") == "Trailing" ? .trailing : .leading)
        _selected = State(initialValue: context.flag("selected"))
    }

    private var content: CanvasContent { CanvasContent(rawValue: context.choice("content")) ?? .plate }

    var body: some View {
        canvas
            .overlay { if context.state == .loading { loading } }
            // While the plate loads, the controls keep their places, disabled, so nothing jumps
            // when it arrives (UI-22).
            .overlay { controls }
            .canvasWindow(height: 440)
            .disabled(context.state != .full)
            .paced(.forge(), value: selected, moves: true)
            .paced(.forge(), value: tool, moves: true)
            .paced(.forge(duration: Tokens.Motion.Duration.slow), value: dock, moves: true)
            .onChange(of: context.flag("selected")) { _, on in selected = on }
            .onChange(of: context.choice("dock")) { _, side in dock = side == "Trailing" ? .trailing : .leading }
            .accessibilityIdentifier(context.id("canvas"))
    }

    private var canvas: some View {
        Group {
            switch content {
            case .plate: BuildPlate(selection: selected ? "cube" : nil)
            default: content.view
            }
        }
        .scaleEffect(zoom)
        .rotation3DEffect(.degrees(flat ? 38 : 0), axis: (x: 1, y: 0, z: 0), anchor: .bottom)
        .paced(.forge(), value: zoom, moves: true)
        .paced(.forge(duration: Tokens.Motion.Duration.slow), value: flat, moves: true)
        .contentShape(.rect)
        .onTapGesture { selected.toggle() }
        .accessibilityAction(named: selected ? Text("Deselect the Cube") : Text("Select the Cube")) { selected.toggle() }
    }

    private var loading: some View {
        Label { Text(context.text("Loading the plate…")) } icon: { ProgressView() }
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, Tokens.Spacing.l)
            .padding(.vertical, Tokens.Spacing.s)
            .glassEffect(.regular, in: .capsule)
    }

    @ViewBuilder private var controls: some View {
        switch context.variant {
        case "groups": groups
        case "strip": strip
        case "appear": appearing
        default: palette
        }
    }

    // A vertical palette with a grabber; undo and redo in their own group.
    private var palette: some View {
        ZStack {
            GlassToolPalette(selection: $tool, dock: $dock) { context.glassMediaPlateToolLabels() }
                .padding(Tokens.Spacing.m)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: dock == .leading ? .leading : .trailing)
            undoRedo
                .padding(Tokens.Spacing.m)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: dock == .leading ? .topTrailing : .topLeading)
            Text(verbatim: context.glassMediaPlateTools.first { $0.id == tool }?.title ?? "")
                .textRole(.caption)
                .font(.caption.weight(.semibold))
                .padding(.horizontal, Tokens.Spacing.m)
                .padding(.vertical, Tokens.Spacing.xs)
                .glassEffect(.regular, in: .capsule)
                .contentTransition(.opacity)
                .padding(Tokens.Spacing.m)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .accessibilityHidden(true)
        }
    }

    private var undoRedo: some View {
        GlassButtonGroup {
            Button { undoCount -= 1 } label: { Label("Undo", systemImage: "arrow.uturn.backward") }
                .disabled(undoCount <= 0)
            Button { undoCount += 1 } label: { Label("Redo", systemImage: "arrow.uturn.forward") }
                .disabled(undoCount >= 2)
        }
    }

    // As Maps and Find My float theirs: a vertical capsule for the view, one for zoom, and the
    // one prominent action alone.
    private var groups: some View {
        ZStack {
            VStack(spacing: Tokens.Spacing.s) {
                GlassButtonGroup(axis: .vertical) {
                    Button { flat.toggle() } label: {
                        Label(flat ? "Show in 3D" : "Show from Above", systemImage: flat ? "view.3d" : "view.2d")
                    }
                    Button { zoom = 1; flat = false } label: { Label("Fit the Plate", systemImage: "viewfinder") }
                    Button {} label: { Label("Layers", systemImage: "square.3.layers.3d") }
                }
                GlassButtonGroup(axis: .vertical) {
                    Button { zoom = min(2, zoom + 0.25) } label: { Label("Zoom In", systemImage: "plus.magnifyingglass") }
                        .disabled(zoom >= 2)
                    Button { zoom = max(0.75, zoom - 0.25) } label: { Label("Zoom Out", systemImage: "minus.magnifyingglass") }
                        .disabled(zoom <= 0.75)
                }
            }
            .padding(Tokens.Spacing.m)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
            undoRedo
                .padding(Tokens.Spacing.m)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
            Button {} label: { Label("Add Model", systemImage: "plus") }
                .labelStyle(.iconOnly)
                .buttonStyle(.glassProminent)
                .buttonBorderShape(.circle)
                .controlSize(.large)
                .padding(Tokens.Spacing.m)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
        }
    }

    // A horizontal palette at the bottom, with the tool's options growing out of it.
    private var strip: some View {
        GlassEffectContainer(spacing: Tokens.Spacing.s) {
            VStack(spacing: Tokens.Spacing.s) {
                HStack(spacing: Tokens.Spacing.s) {
                    ForEach(context.glassMediaToolOptions(tool), id: \.id) { option in
                        Button {} label: {
                            Label(option.title, systemImage: option.systemImage)
                                .textRole(.button)
                                .font(.subheadline.weight(.medium))
                                .padding(.horizontal, Tokens.Spacing.m)
                                .frame(minHeight: Tokens.Size.hitTarget)
                                .contentShape(.capsule)
                        }
                        .buttonStyle(.plain)
                        .glassEffect(.regular.interactive(), in: .capsule)
                        .glassEffectID("\(tool).\(option.id)", in: glass)
                    }
                }
                GlassToolPalette(selection: $tool, axis: .horizontal) { context.glassMediaPlateToolLabels() }
                    .glassEffectID("palette", in: glass)
            }
        }
        .padding(Tokens.Spacing.m)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
    }

    // Select alone until something is selected; then its actions grow out of it.
    private var appearing: some View {
        GlassEffectContainer(spacing: Tokens.Spacing.s) {
            HStack(spacing: Tokens.Spacing.s) {
                if selected {
                    GlassIconButton(title: Text(context.text("Duplicate")), systemImage: "plus.square.on.square") {}
                        .glassEffect(.regular.interactive(), in: .circle)
                        .glassEffectID("duplicate", in: glass)
                    GlassIconButton(title: Text(context.text("Lay Flat")), systemImage: "square.bottomhalf.filled") {}
                        .glassEffect(.regular.interactive(), in: .circle)
                        .glassEffectID("flat", in: glass)
                    GlassIconButton(title: Text(context.text("Delete")), systemImage: "trash", role: .destructive) { selected = false }
                        .glassEffect(.regular.interactive(), in: .circle)
                        .glassEffectID("delete", in: glass)
                }
                GlassIconButton(title: selected ? Text("Done") : Text("Select"), systemImage: selected ? "checkmark" : "cursorarrow") {
                    selected.toggle()
                }
                .contentTransition(.symbolEffect(.replace))
                .glassEffect(.regular.interactive(), in: .circle)
                .glassEffectID("select", in: glass)
            }
        }
        .padding(Tokens.Spacing.m)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
        .sensoryFeedback(.selection, trigger: selected)
    }
}

// MARK: - Floating mode switch

private struct FloatingModeSwitchStage: View {
    let context: EntryContext
    @State private var mode: String
    @State private var swiped = false
    @Environment(\.forgeMotion) private var motion

    init(context: EntryContext) {
        self.context = context
        _mode = State(initialValue: context.variant == "viewer" ? "solid" : "arrange")
    }

    private var modes: [(id: String, title: String, systemImage: String)] {
        if context.variant == "viewer" {
            return [("solid", context.text("Solid"), "cube.fill"),
                    ("layers", context.text("Layers"), "square.stack.3d.up"),
                    ("xray", context.text("X-Ray"), "cube.transparent")]
        }
        return [("arrange", context.text("Arrange"), "square.on.square.dashed"),
                ("paint", context.text("Paint"), "paintbrush.pointed"),
                ("preview", context.text("Preview"), "square.3.layers.3d.down.right")]
    }

    private var atBottom: Bool { context.choice("position") == "Bottom" }

    var body: some View {
        ZStack { canvas.id(mode).transition(.opacity) }
            .paced(.forge(), value: mode)
            .swipesBetweenModes(context.flag("swipe") ? modes.map(\.id) : [], selection: $mode)
            .overlay(alignment: atBottom ? .bottom : .top) {
                FloatingModeSwitch(Text("Mode"), selection: $mode) {
                    ForEach(modes, id: \.id) { mode in
                        Group {
                            if context.variant == "symbols" {
                                Label(mode.title, systemImage: mode.systemImage).labelStyle(.iconOnly)
                            } else {
                                Label(mode.title, systemImage: mode.systemImage)
                            }
                        }
                        .tag(mode.id)
                    }
                }
                .padding(Tokens.Spacing.m)
                    .accessibilityIdentifier(context.id("switch"))
            }
            .overlay(alignment: atBottom ? .top : .bottom) {
                if context.flag("swipe"), !swiped {
                    InstructionCapsule(Text(context.text("Swipe across the plate to switch modes")), systemImage: "hand.draw")
                        .padding(Tokens.Spacing.m)
                        .transition(.opacity)
                }
            }
            .canvasWindow(height: 420)
            .disabled(context.state == .disabled)
            .onChange(of: mode) { withAnimation(motion.resolve(.forge())) { swiped = true } }
            .onChange(of: context.variant) { mode = modes[0].id }
    }

    @ViewBuilder private var canvas: some View {
        switch mode {
        case "paint":
            BuildPlate(parts: PlatePart.samples.enumerated().map { index, part in
                var painted = part
                painted.color = Color(Tokens.GCode.Tool.all[(index + 3) % Tokens.GCode.Tool.all.count])
                return painted
            })
        case "preview": LayerPreview(layer: 210, layers: 300)
        case "solid": BuildPlate(parts: [PlatePart.samples[1]], selection: nil)
        case "layers": LayerPreview(layer: 240, layers: 300, marks: [100, 200], style: .filaments)
        case "xray": LayerPreview(layer: 300, layers: 300, style: .cutaway)
        default: BuildPlate()
        }
    }
}

// MARK: - Layer scrubber

/// A clock that calls `tick` every `interval` from when it appears, for as long as it's in
/// the view.
private struct PlaybackClock: View {
    let interval: TimeInterval
    let tick: () -> Void
    @State private var start = Date.now

    var body: some View {
        TimelineView(.periodic(from: start, by: interval)) { timeline in
            Color.clear.onChange(of: timeline.date) { tick() }
        }
        .accessibilityHidden(true)
    }
}

private struct LayerScrubberStage: View {
    let context: EntryContext
    @State private var layer: Int
    @State private var playing: Bool
    @Environment(\.forgeMotion) private var motion

    init(context: EntryContext) {
        self.context = context
        _layer = State(initialValue: max(1, Int(Double(context.count("layers")) * 0.42)))
        _playing = State(initialValue: context.flag("playing"))
    }

    private var layers: Int { context.count("layers") }

    private var marks: [Int] {
        if context.variant == "changes" { return [layers / 3, layers * 2 / 3] }
        switch context.choice("marks") {
        case "Pause": return [layers * 3 / 5]
        case "Filament changes": return [layers / 3, layers * 2 / 3]
        default: return []
        }
    }

    var body: some View {
        LayerPreview(layer: layer, layers: layers, marks: marks,
                     style: context.variant == "changes" || context.choice("marks") == "Filament changes" ? .filaments : .features)
            .redacted(reason: context.state == .loading ? .placeholder : [])
            .overlay(alignment: .topLeading) {
                if context.variant == "changes" { legend.padding(Tokens.Spacing.m) }
            }
            .overlay {
                if context.state == .loading {
                    Label { Text(context.text("Preparing the preview…")) } icon: { ProgressView() }
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, Tokens.Spacing.l)
                        .padding(.vertical, Tokens.Spacing.s)
                        .glassEffect(.regular, in: .capsule)
                }
            }
            .overlay(alignment: .bottom) {
                LayerScrubber(layer: $layer, layers: layers, marks: marks,
                              isPlaying: context.variant == "steps" ? nil : $playing) { layer in
                    context.glassMediaLayer(layer)
                }
                .padding(Tokens.Spacing.m)
                .disabled(context.state != .full)
                .accessibilityIdentifier(context.id("scrubber"))
            }
            .canvasWindow(height: 460)
            .onChange(of: layers) { layer = min(layer, layers) }
            .onChange(of: context.flag("playing")) { _, on in playing = on }
            .background {
                // Playback is what Play does, so it keeps going under Reduce Motion; only the
                // speed changes it.
                if playing, motion.speed > 0 {
                    PlaybackClock(interval: motion.duration(Tokens.Motion.Duration.quick / 3)) {
                        layer = layer >= layers ? 1 : layer + 1
                    }
                }
            }
    }

    /// The filament each section prints with, as Weather's legend card shows a scale.
    private var legend: some View {
        let bounds = [1] + marks.map { $0 + 1 }
        let names = [context.text("Orange PLA"), context.text("Blue PLA"), context.text("Green PETG")]
        return VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
            ForEach(bounds.indices, id: \.self) { index in
                let to = index + 1 < bounds.count ? bounds[index + 1] - 1 : layers
                Label {
                    Text("\(names[index % names.count]) · \(context.number(Double(bounds[index])))–\(context.number(Double(to)))")
                        .textRole(.caption)
                        .monospacedDigit()
                } icon: {
                    Image(systemName: layer >= bounds[index] ? "circle.fill" : "circle")
                        .foregroundStyle(Color(Tokens.GCode.Tool.all[index % Tokens.GCode.Tool.all.count]))
                }
                .font(.caption)
            }
        }
        .padding(Tokens.Spacing.m)
        .glassEffect(.regular, in: .rect(cornerRadius: Tokens.Radius.l))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Transform handles

private struct TransformHandlesStage: View {
    let context: EntryContext
    @State private var part = PlatePart.samples[0]
    @State private var tool = "move"
    @Environment(\.forgeMotion) private var motion

    private var grid: Double { Double(context.choice("grid").split(separator: " ").first ?? "10") ?? 10 }

    private var tools: Set<TransformTool> {
        guard context.variant == "palette" else { return Set(TransformTool.allCases) }
        return [TransformTool(rawValue: tool) ?? .move]
    }


    var body: some View {
        ZStack {
            BuildPlate(parts: [part] + (context.flag("second") ? [PlatePart.samples[1]] : []), selection: part.id)
            TransformHandles(part: $part, tools: tools, snapping: context.flag("snapping"), grid: grid) { part, tool in
                readout(part, tool)
            }
            .accessibilityIdentifier(context.id("handles"))
        }
        .overlay(alignment: .leading) {
            if context.variant == "palette" {
                GlassToolPalette(selection: $tool) {
                    context.glassMediaPlateToolLabels { TransformTool(rawValue: $0) != nil }
                }
                .padding(Tokens.Spacing.m)
            }
        }
        .overlay(alignment: .topTrailing) {
            GlassButtonGroup {
                Button { withAnimation(motion.resolveMovement(.forge())) { part = PlatePart.samples[0] } } label: {
                    Label("Reset", systemImage: "arrow.counterclockwise")
                }
                .disabled(part == PlatePart.samples[0])
            }
            .padding(Tokens.Spacing.m)
        }
        .overlay(alignment: .bottom) {
            if context.variant == "buttons" { nudges.padding(Tokens.Spacing.m) }
        }
        .canvasWindow(height: 460)
        .disabled(context.state == .disabled)
    }

    private func readout(_ part: PlatePart, _ tool: TransformTool) -> Text {
        switch tool {
        case .move:
            Text("X \(context.length(part.center.x, fractionDigits: 0)) · Y \(context.length(part.center.y, fractionDigits: 0))")
        case .rotate:
            Text(Measurement(value: part.rotation.truncatingRemainder(dividingBy: 360), unit: UnitAngle.degrees),
                 format: .measurement(width: .narrow, numberFormatStyle: .number.precision(.fractionLength(0))))
        case .scale:
            Text(part.scale, format: .percent.precision(.fractionLength(0)))
        }
    }

    // Every drag has buttons that do the same.
    private var nudges: some View {
        let step = context.flag("snapping") ? grid : 1
        return GlassEffectContainer(spacing: Tokens.Spacing.s) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Tokens.Spacing.s) { moveGroup(step); turnGroup; scaleGroup }
                VStack(spacing: Tokens.Spacing.s) {
                    moveGroup(step)
                    HStack(spacing: Tokens.Spacing.s) { turnGroup; scaleGroup }
                }
            }
        }
    }

    private func move(_ dx: Double, _ dy: Double) {
        part.center = CGPoint(x: min(max(part.center.x + dx, 0), 220), y: min(max(part.center.y + dy, 0), 220))
    }

    private func moveGroup(_ step: Double) -> some View {
        GlassButtonGroup {
            Button { move(-step, 0) } label: { Label("Move Left", systemImage: "arrow.left") }
            Button { move(step, 0) } label: { Label("Move Right", systemImage: "arrow.right") }
            Button { move(0, -step) } label: { Label("Move Back", systemImage: "arrow.up") }
            Button { move(0, step) } label: { Label("Move Forward", systemImage: "arrow.down") }
        }
    }

    private var turnGroup: some View {
        GlassButtonGroup {
            Button { part.rotation -= 15 } label: { Label("Turn Left 15°", systemImage: "rotate.left") }
            Button { part.rotation += 15 } label: { Label("Turn Right 15°", systemImage: "rotate.right") }
        }
    }

    private var scaleGroup: some View {
        GlassButtonGroup {
            Button { part.scale = max(0.25, part.scale - 0.05) } label: { Label("Smaller", systemImage: "minus") }
            Button { part.scale = min(3, part.scale + 0.05) } label: { Label("Larger", systemImage: "plus") }
        }
    }
}

// MARK: - Canvas editor

private struct CanvasEditorStage: View {
    let context: EntryContext
    @Environment(\.presentsOnAppear) private var presentsOnAppear
    @Environment(\.isGalleryThumbnail) private var isThumbnail
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var tab = 1
    @State private var editsPlate = false
    /// Whether the editor opens from a tap on its row, and so zooms out of it.
    @State private var zoomsFromRow = false
    @State private var showsObjects = false
    @State private var showsInspector = false
    @State private var mode = "arrange"
    @State private var selection: String? = "cube"
    @State private var objectsDetent = Self.peekDetent
    @Namespace private var zoom

    /// The objects sheet's smallest detent, where it rests over the bottom bar only.
    private static let peekDetent = PresentationDetent.height(Tokens.Size.hitTarget * 3)

    /// The inspector is a sheet in a compact width and a column beside the plate in a regular one.
    private var inspectorIsSheet: Bool { showsInspector && sizeClass == .compact }

    /// Whether a sheet sits over the bottom bar: it does at every detent, so the bar's mode switch
    /// and Slice would only show through it as a blur.
    private var sheetCoversBottomBar: Bool { showsObjects || inspectorIsSheet }

    /// Whether a sheet reaches the view controls halfway up the trailing edge: above its smallest
    /// detent it does. As Maps hides its floating controls beside its sheet, they go while it's up.
    private var sheetCoversViewControls: Bool { (showsObjects && objectsDetent != Self.peekDetent) || inspectorIsSheet }

    var body: some View {
        TabView(selection: $tab) {
            Tab(value: 0) { simplePage(context.text("Library"), systemImage: "books.vertical") } label: {
                Label(context.text("Library"), systemImage: "books.vertical")
            }
            Tab(value: 1) {
                NavigationStack {
                    // A cover can't open in a thumbnail, so the card shows the editor in place.
                    if isThumbnail { editor } else { createPage }
                }
            } label: {
                Label(context.text("Create"), systemImage: "plus.square.on.square")
            }
            Tab(value: 2) { simplePage(context.text("Printer"), systemImage: "printer") } label: {
                Label(context.text("Printer"), systemImage: "printer")
            }
        }
        .fullScreenCover(isPresented: $editsPlate) {
            if zoomsFromRow {
                NavigationStack { editor }
                    .zoomTransition(from: "plate", in: zoom)
            } else {
                // Opened on its own (Try It), with no tap to grow from: a zoom out of a row that's
                // still sliding in with its sheet stalls halfway and leaves the editor's bars
                // without touches, so it takes the cover's own transition.
                NavigationStack { editor }
            }
        }
        .onAppear { if presentsOnAppear { editsPlate = true } }
    }

    private func simplePage(_ title: String, systemImage: String) -> some View {
        NavigationStack {
            ContentUnavailableView(title, systemImage: systemImage)
                .navigationTitle(title)
        }
    }

    private var createPage: some View {
        List {
            Section(context.text("Plates")) {
                Button { zoomsFromRow = true; editsPlate = true } label: {
                    Label { Text(context.text("Plate 1")).foregroundStyle(.primary) } icon: { Image(systemName: "square.on.square.dashed") }
                }
                .zoomSource(id: "plate", in: zoom)
            }
        }
        .navigationTitle(context.text("Create"))
    }

    private var parts: [PlatePart] { context.state == .empty ? [] : PlatePart.samples }

    private var editor: some View {
        Group {
            if mode == "preview" {
                LayerPreview(layer: 210, layers: 300)
            } else {
                BuildPlate(parts: parts, selection: selection)
            }
        }
        .ignoresSafeArea()
        .overlay {
            if context.state == .empty {
                // Over the empty plate, the words sit on a material so they read on the canvas.
                // A material, not glass: the empty state is content, and glass stays on the
                // control layer (rule 33): the regular one, which keeps the most of the plate
                // with the description readable.
                ContentUnavailableView {
                    Label(context.text("Empty Plate"), systemImage: "square.dashed")
                } description: {
                    // Primary: the secondary level measured 3.7:1 on this material over the
                    // plate, under UI-41's 4.5:1, and no material brought it there.
                    Text(context.text("Add a model from your library or Discover."))
                        .foregroundStyle(.primary)
                } actions: {
                    Button(context.text("Add Model")) {}.buttonStyle(.bordered)
                }
                .fixedSize(horizontal: false, vertical: true)
                .background(.regularMaterial, in: .rect(cornerRadius: Tokens.Radius.xl))
                // Clear of the view controls on the trailing edge, and as far in on the leading one.
                .padding(.horizontal, Tokens.Size.hitTarget + Tokens.Spacing.xl)
            } else if context.state == .loading {
                Label { Text(context.text("Loading the plate…")) } icon: { ProgressView() }
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, Tokens.Spacing.l)
                    .padding(.vertical, Tokens.Spacing.s)
                    .glassEffect(.regular, in: .capsule)
            }
        }
        .overlay(alignment: .trailing) {
            if !sheetCoversViewControls {
                GlassButtonGroup(axis: .vertical) {
                    Button {} label: { Label("Fit the Plate", systemImage: "viewfinder") }
                    Button {} label: { Label("Show from Above", systemImage: "view.2d") }
                    Button {} label: { Label("Layers", systemImage: "square.3.layers.3d") }
                }
                .padding(Tokens.Spacing.m)
                .transition(.opacity)
            }
        }
        .paced(.forge(), value: sheetCoversViewControls)
        .navigationTitle(context.text("Plate 1"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { editorToolbar }
        .toolbarVisibility(sheetCoversBottomBar ? .hidden : .automatic, for: .bottomBar)
        .sheet(isPresented: $showsObjects) { objectsSheet }
        .inspector(isPresented: $showsInspector) { inspector }
        .onAppear {
            guard presentsOnAppear else { return }
            showsObjects = context.variant == "sheet"
            showsInspector = context.variant == "inspector"
        }
    }

    @ToolbarContentBuilder private var editorToolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button(role: .close) { editsPlate = false }
        }
        ToolbarItemGroup(placement: .topBarTrailing) {
            Button {} label: { Label("Undo", systemImage: "arrow.uturn.backward") }
            Button {} label: { Label("Redo", systemImage: "arrow.uturn.forward") }.disabled(true)
        }
        ToolbarSpacer(.fixed, placement: .topBarTrailing)
        ToolbarItem(placement: .topBarTrailing) {
            if context.variant == "inspector" {
                Button { showsInspector.toggle() } label: { Label("Inspector", systemImage: "sidebar.trailing") }
            } else {
                Button { showsObjects.toggle() } label: { Label("Objects", systemImage: "list.bullet") }
            }
        }
        modeAndSlice
    }

    /// The mode switch and Slice, in whichever bottom bar is showing: the editor's, or, while a
    /// sheet covers that one, the sheet's own, so a raised sheet never takes them away.
    @ToolbarContentBuilder private var modeAndSlice: some ToolbarContent {
        ToolbarItem(placement: .bottomBar) { modePicker }
        if context.flag("slice") {
            ToolbarSpacer(.flexible, placement: .bottomBar)
            ToolbarItem(placement: .bottomBar) { sliceButton }
        }
    }

    private var modePicker: some View {
        Picker("Mode", selection: $mode) {
            Label(context.text("Arrange"), systemImage: "square.on.square.dashed").tag("arrange")
            Label(context.text("Paint"), systemImage: "paintbrush.pointed").tag("paint")
            Label(context.text("Preview"), systemImage: "square.3.layers.3d.down.right").tag("preview")
        }
        .pickerStyle(.segmented)
        .fixedSize()
    }

    private var sliceButton: some View {
        Button {} label: { Label(context.text("Slice"), systemImage: "square.stack.3d.down.right") }
            .buttonStyle(.glassProminent)
            .disabled(context.state != .full)
    }

    private var objectsSheet: some View {
        NavigationStack {
            List(selection: $selection) {
                Section(context.text("On the plate")) {
                    ForEach(parts) { part in
                        Label {
                            Text(context.text(part.id == "cube" ? "Calibration cube" : "Temperature tower"))
                        } icon: {
                            Image(systemName: part.id == "cube" ? "cube.fill" : "cylinder.fill").foregroundStyle(part.color)
                        }
                        .tag(part.id)
                    }
                }
                Section {
                    Button {} label: { Label(context.text("Add Model"), systemImage: "plus") }
                }
            }
            .navigationTitle(context.text("Objects"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { modeAndSlice }
        }
        .presentationDetents([Self.peekDetent, .medium, .large], selection: $objectsDetent)
        .presentationBackgroundInteraction(.enabled(upThrough: .medium))
        .interactiveDismissDisabled()
    }

    private var inspector: some View {
        inspectorForm
            // An inspector's sheet draws no toolbar of its own, so while it's a sheet over the
            // editor's bottom bar, the mode switch and Slice ride in a bar pinned to its bottom.
            .safeAreaBar(edge: .bottom) {
                if inspectorIsSheet {
                    HStack {
                        modePicker
                        Spacer(minLength: Tokens.Spacing.m)
                        if context.flag("slice") { sliceButton }
                    }
                    .padding(.horizontal)
                    .padding(.vertical, Tokens.Spacing.s)
                }
            }
            .inspectorColumnWidth(ideal: Tokens.Size.inspectorWidth)
            .presentationDetents([.medium, .large])
            .presentationBackgroundInteraction(.enabled(upThrough: .medium))
    }

    private var inspectorForm: some View {
        Form {
            Section(context.text("Calibration cube")) {
                LabeledContent("X", value: context.length(72, fractionDigits: 0))
                LabeledContent("Y", value: context.length(128, fractionDigits: 0))
                LabeledContent(context.text("Rotation"), value: "18°")
                LabeledContent(context.text("Scale"), value: 1, format: .percent)
            }
            Section {
                Button(context.text("Lay Flat"), systemImage: "square.bottomhalf.filled") {}
                Button(context.text("Center on Plate"), systemImage: "align.horizontal.center") {}
            }
        }
    }
}
