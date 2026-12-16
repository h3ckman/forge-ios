// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

// The control layer over a capture feed (`docs/plans/gallery-capture.md` §2, "Controls over the
// camera"), including both mode switches and both hidden-menu reveals for checkpoint 0b.

extension CaptureEntries {
    static let shutter = GalleryEntry(
        id: "kit.capture-shutter", name: "Shutter",
        summary: "The one big target: tap for a photo, hold for a series, busy while saving.",
        group: .mediaAndCapture, layer: .component, status: .needsReview,
        variants: [Variant("photo", "Photo"),
                   Variant("series", "Hold for a Series", note: "Touch and hold to take photos while held, or tap to start and tap to stop."),
                   Variant("busy", "Saving")],
        states: [.full, .loading, .disabled],
        controls: [.captureFeed],
        rules: [48, 43, 39, 24],
        builtFrom: ["CaptureShutter", "Button", "ShutterButtonStyle", "HoldShutterButtonStyle", "PrimitiveButtonStyle", ".onLongPressGesture(minimumDuration:perform:onPressingChanged:)", "ProgressView(value:)", ".progressViewStyle(.ring(track: false))", ".sensoryFeedback(.impact(weight: .heavy), trigger:)",
                    ".sensoryFeedback(trigger:_:)", ".accessibilityAction(.magicTap)", "ProgressView", "LastCaptureButton"],
        usedIn: ["Create › Part", "Create › Scan"],
        whenToUse: "The capture action, centered at the bottom (or the trailing edge in landscape): a photo per tap, a series while held for scanning, and a busy state while the photos save. Magic Tap takes the photo from anywhere. It's a `Button` in Camera's shape (`ShutterButtonStyle`, or `HoldShutterButtonStyle` for the hold), so the button's behavior and accessibility stay; the camera button (`onCameraCaptureEvent`) does the same.",
        whenNotToUse: "Not for anything but capturing; never two shutters on a screen.",
        motion: "The disc dips under the finger; in a series it becomes a stop square and the ring fills. With Reduce Motion it doesn't dip, and the ring still fills.",
        snippet: """
        CaptureShutter(Text("Take Photo")) { camera.takePhoto() }
        CaptureShutter(Text("Scan"), isRunning: $scanning, progress: shots / 40)
        // or any button:
        Button("Take Photo") { camera.takePhoto() }.buttonStyle(.shutter)
        """,
        stage: .inline(minHeight: 480), backdrop: .plain, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        ShutterStage(context: context)
    }

    static let modeSwitch = GalleryEntry(
        id: "kit.capture-mode-switch", name: "Mode Switch",
        summary: "Part · Scan: a segmented control on glass, or Camera's swipe strip. Checkpoint 0b picks one.",
        group: .mediaAndCapture, layer: .pattern, status: .needsReview,
        variants: [Variant("segmented", "Segmented on Glass"),
                   Variant("strip", "Swipe Strip", note: "Swipe the strip or the picture, or tap a mode.")],
        controls: [.textLength, .captureFeed, .choice("modes", "Modes", ["Part · Scan", "Four Tools"])],
        rules: [48, 20, 30, 33, 43, 39],
        builtFrom: ["FloatingModeSwitch", "CaptureModeStrip", "Picker(.segmented)", ".glassEffect(.regular, in: .capsule)",
                    ".scrollTargetBehavior(.viewAligned)", ".scrollPosition(id:anchor:)", "swipesBetweenModes(_:selection:)"],
        usedIn: ["Create"],
        whenToUse: "Switching what the camera is for (D-45: Part and Scan, later tools). Segmented on glass is the native instant switch (rule 20) and always shows every mode; the strip is Camera's, scales to more modes, and lets the person swipe on the picture. Both put the chosen mode in the accent.",
        whenNotToUse: "Not for settings of the current mode (they go in More or the disclosure). Never both on one screen.",
        motion: "The selection slides (segmented) or the strip snaps to center; the coaching under it replaces itself. With Reduce Motion the selection changes at once.",
        snippet: """
        FloatingModeSwitch(Text("Mode"), selection: $goal) {
            Label("Part", systemImage: "cube").tag(Goal.part)
            Label("Scan", systemImage: "view.3d").tag(Goal.scan)
        }
        CaptureModeStrip(Text("Mode"), selection: $goal) { … }
        feed.swipesBetweenModes(Goal.allCases, selection: $goal)
        """,
        stage: .inline(minHeight: 480), backdrop: .plain, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        ModeSwitchStage(context: context)
    }

    static let zoom = GalleryEntry(
        id: "kit.capture-zoom-dial", name: "Zoom Dial",
        summary: "Lens stops you tap, which turn into a wheel when you drag across them.",
        group: .mediaAndCapture, layer: .component, status: .needsReview,
        variants: [Variant("three", "0.5× · 1× · 2×"), Variant("macro", "With Macro", note: "Close to the part the ultra wide focuses near, and Macro shows."),
                   Variant("two", "1× · 2×")],
        controls: [.captureFeed],
        rules: [48, 43, 35, 39],
        builtFrom: ["ZoomDial", ".glassEffect(.regular.interactive(), in: .circle)", "DragGesture", ".accessibilityAdjustableAction",
                    ".sensoryFeedback(.selection, trigger:)", "CaptureBadge"],
        usedIn: ["Create › Part"],
        whenToUse: "Choosing a lens or any zoom between, over the bottom of the feed. Tap a stop; drag across the stops for the wheel. VoiceOver adjusts it and offers each stop as an action.",
        whenNotToUse: "Not under Object Capture, which picks its lens itself.",
        motion: "The stops fold into a wheel while you drag and back a moment after; a tick per notch and a click per stop. With Reduce Motion the wheel appears without the fold.",
        snippet: "ZoomDial(zoom: $zoom, stops: [0.5, 1, 2])",
        stage: .inline(minHeight: 480), backdrop: .plain, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        ZoomStage(context: context)
    }

    static let hudToggles = GalleryEntry(
        id: "kit.capture-hud-toggles", name: "HUD Toggles",
        summary: "Torch, grid, level, mesh and depth as glass circles that fill when on.",
        group: .mediaAndCapture, layer: .pattern, status: .needsReview,
        variants: [Variant("row", "Row"), Variant("column", "Column", note: "Beside the feed, as in landscape and on iPad.")],
        controls: [.captureFeed],
        rules: [48, 30, 42, 43, 33],
        builtFrom: ["Toggle", "GlassToggleStyle", ".toggleStyle(.glass)",
                    ".contentTransition(.symbolEffect(.replace))", "GlassEffectContainer"],
        usedIn: ["Create › Part", "Create › Scan"],
        whenToUse: "Settings you flip while the camera runs and see at once: the torch, the grid, the level, the mesh, the depth view. On, iOS draws a toggle selected; the torch also swaps its symbol (rule 42). Each changes the feed here.",
        whenNotToUse: "Not for more than about five; the rest go in More or the disclosure. Not for actions (use buttons).",
        motion: "iOS's glass shows the state; a symbol that changes with it swaps with a replace effect. With Reduce Motion the symbol swaps at once.",
        snippet: """
        GlassEffectContainer {
            HStack {
                Toggle(isOn: $torch) { Label("Torch", systemImage: torch ? "flashlight.on.fill" : "flashlight.off.fill") }
                Toggle(isOn: $grid) { Label("Grid", systemImage: "squareshape.split.3x3") }
            }
            .toggleStyle(.glass)
        }
        """,
        stage: .inline(minHeight: 480), backdrop: .plain, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        HUDTogglesStage(context: context)
    }

    static let hiddenMenus = GalleryEntry(
        id: "kit.capture-hidden-menus", name: "Hidden Menus",
        summary: "Options out of the way until asked for: More with long-press shortcuts, or Camera's top disclosure.",
        group: .mediaAndCapture, layer: .pattern, status: .needsReview,
        variants: [Variant("more", "More and Long Press", note: "Long-press the mode switch or the lens for their options; the same options are in More."),
                   Variant("disclosure", "Top Disclosure", note: "The chevron opens a row of controls out of itself.")],
        controls: [.captureFeed],
        rules: [48, 19, 43, 33, 38, 39],
        builtFrom: ["CaptureMoreMenu", "Menu(content:label:primaryAction:)", ".contextMenu", "CaptureDisclosure", "DisclosureGroup(isExpanded:)", "GlassDisclosureGroupStyle", ".disclosureGroupStyle(.glass)",
                    "GlassEffectContainer", ".glassEffectID(_:in:)", "Picker(.menu)"],
        usedIn: ["Create"],
        whenToUse: "Options that matter now and then: overlays, units, recording, the lens's lock. Both reveals keep a visible way in, since a long press alone can't be found (rule 43). Checkpoint 0b picks one; Camera Control's own menus (the system draws them) sit over either.",
        whenNotToUse: "Not for the shutter, the mode or anything used every time.",
        motion: "The menu grows from its button; the disclosure's row morphs out of the chevron and back into it. With Reduce Motion the row appears at once.",
        snippet: """
        CaptureMoreMenu(Text("More")) {
            Section("Overlays") { Toggle("Grid", isOn: $grid) }
        }
        CaptureDisclosure(Text("Controls"), isExpanded: $open) {
            Toggle(isOn: $torch) { Label("Torch", systemImage: torch ? "flashlight.on.fill" : "flashlight.off.fill") }
        }
        """,
        stage: .inline(minHeight: 480), backdrop: .plain, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        HiddenMenusStage(context: context)
    }

    static let toolTray = GalleryEntry(
        id: "kit.capture-tool-tray", name: "Tool Tray",
        summary: "Up to two tools each side of the shutter, with the last capture.",
        group: .mediaAndCapture, layer: .pattern, status: .needsReview,
        variants: [Variant("part", "Part"), Variant("scan", "Scan"), Variant("landscape", "Landscape", note: "A column at the trailing edge.")],
        states: [.full, .disabled],
        controls: [.textLength, .captureFeed, .count("photos", "Photos taken", 0...60, initial: 3)],
        rules: [48, 30, 36, 43, 44, 3],
        builtFrom: ["CaptureToolTray", "CaptureShutter", "LastCaptureButton", "Button", "Toggle", ".toggleStyle(.button)",
                    ".buttonStyle(.glass(_:))", "Glass.tint(_:)", "GlassEffectContainer", "Group(subviews:)",
                    ".accessibilityShowsLargeContentViewer()"],
        usedIn: ["Create"],
        whenToUse: "The bottom of a capture screen: the shutter centered, the last capture at the start, and the goal's tools as labeled glass circles (D-45: Import, Measure, then the goal's own). The tool in use fills with the accent.",
        whenNotToUse: "Not for more than two tools a side; the rest go in More.",
        motion: "Tools fill when chosen; the photo count rolls. With Reduce Motion they change at once.",
        snippet: """
        CaptureToolTray {
            CaptureShutter(Text("Take Photo")) { takePhoto() }
        } leading: {
            Button("Import", systemImage: "photo.on.rectangle") { importPhotos() }
            Toggle("Measure", systemImage: "ruler", isOn: $measuring)
        } trailing: {
            Toggle("Caliper", systemImage: "textformat.123", isOn: $readsCaliper)
        } extra: {
            LastCaptureButton(Text("Photos"), count: photos.count) { review() } thumbnail: { latest }
        }
        """,
        stage: .inline(minHeight: 480), backdrop: .plain, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        ToolTrayStage(context: context)
    }
}

// MARK: - Shutter

private struct ShutterStage: View {
    let context: EntryContext
    @State private var shots = 0
    @State private var running = false
    @State private var dim = false
    @Environment(\.forgeMotion) private var motion

    private static let seriesLength = 36

    var body: some View {
        let busy = context.variant == "busy" || context.state == .loading
        CaptureStage(context: context) { size, view in
            VStack {
                if running {
                    context.coaching(.named("walk"))
                        .transition(motion.transition(AnyTransition(.blurReplace)))
                }
                Spacer()
                HStack {
                    LastCaptureButton(Text(context.text("Photos")), count: shots) {} thumbnail: { CaptureThumbnail() }
                        .opacity(shots > 0 ? 1 : 0)
                    Spacer()
                    shutter(busy: busy)
                    Spacer()
                    Color.clear.frame(width: Tokens.Size.hitTarget, height: Tokens.Size.hitTarget)
                }
                .padding(.horizontal, Tokens.Spacing.xl)
                if busy {
                    Text(context.text("Saving 36 photos…", long: "Saving 36 photos to the project…"))
                        .textRole(.caption)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, Tokens.Spacing.l)
            .paced(value: running)
        }
        .overlay { Color.black.opacity(dim ? 0.7 : 0).allowsHitTesting(false) }
        .disabled(context.state == .disabled)
        .task(id: running) {
            guard running else { return }
            while running, shots < Self.seriesLength, !Task.isCancelled {
                try? await Task.sleep(for: .seconds(max(0.15, motion.duration(0.35))))
                if running { shots += 1 }
            }
            running = false
        }
        .onChange(of: context.variant) { shots = 0; running = false }
    }

    @ViewBuilder private func shutter(busy: Bool) -> some View {
        if context.variant == "series" {
            CaptureShutter(Text(context.text("Scan")), isRunning: $running, progress: Double(shots) / Double(Self.seriesLength))
        } else {
            CaptureShutter(Text(context.text("Take Photo")), isBusy: busy, progress: busy ? 0.6 : nil) {
                shots += 1
                withAnimation(motion.resolve(.easeOut(duration: Tokens.Motion.Duration.quick / 2))) { dim = true }
                withAnimation(motion.resolve(.easeIn(duration: Tokens.Motion.Duration.standard))?.delay(motion.duration(Tokens.Motion.Duration.quick))) { dim = false }
            }
        }
    }
}

// MARK: - Mode switch

/// The sample modes: Create's two goals, or four tools.
private func captureModes(_ context: EntryContext) -> [(id: String, title: String, systemImage: String)] {
    var modes: [(id: String, title: String, systemImage: String)] = [("part", context.text("Part"), "cube"),
                                                                     ("scan", context.text("Scan"), "view.3d")]
    if context.choice("modes") == "Four Tools" {
        modes += [("measure", context.text("Measure"), "ruler"),
                  ("caliper", context.text("Caliper"), "textformat.123")]
    }
    return modes
}

/// The sample modes as a mode switch's content.
private func captureModeLabels(_ context: EntryContext) -> some View {
    ForEach(captureModes(context), id: \.id) { mode in
        Label(mode.title, systemImage: mode.systemImage).tag(mode.id)
    }
}

private func modeHint(_ mode: String) -> CaptureHint {
    switch mode {
    case "scan": .named("walk")
    case "measure": CaptureHint(id: "measure", text: "Tap two points", long: "Tap the two ends of what you want to measure",
                                systemImage: "point.topleft.down.to.point.bottomright.curvepath", tone: .guide)
    case "caliper": CaptureHint(id: "caliper", text: "Show the caliper's display", long: "Hold the caliper's display in the frame",
                                systemImage: "textformat.123", tone: .guide)
    default: .named("point")
    }
}

private struct ModeSwitchStage: View {
    let context: EntryContext
    @State private var mode = "part"
    @Environment(\.forgeMotion) private var motion

    var body: some View {
        CaptureStage(context: context, overlay: mode == "scan" ? .mesh(.quiet) : .none) { size, view in
            VStack(spacing: Tokens.Spacing.m) {
                context.coaching(modeHint(mode))
                    .id(mode)
                    .transition(motion.transition(AnyTransition(.blurReplace)))
                Spacer()
                if context.variant == "strip" {
                    CaptureModeStrip(Text(context.text("Mode")), selection: $mode) { captureModeLabels(context) }
                } else {
                    FloatingModeSwitch(Text(context.text("Mode")), selection: $mode) { captureModeLabels(context) }
                        .environment(\.colorScheme, .dark)
                }
                CaptureShutter(Text(context.text(mode == "scan" ? "Scan" : "Take Photo"))) {}
            }
            .padding(.vertical, Tokens.Spacing.l)
            .paced(value: mode)
        }
        .swipesBetweenModes(captureModes(context).map(\.id), selection: $mode)
        .onChange(of: context.choice("modes")) { mode = "part" }
    }
}

// MARK: - Zoom

private struct ZoomStage: View {
    let context: EntryContext
    @State private var zoom = 1.0
    @Environment(\.forgeMotion) private var motion

    private var stops: [Double] {
        switch context.variant {
        case "two": [1, 2]
        default: [0.5, 1, 2]
        }
    }

    /// Macro: below 1× the phone is near enough that the ultra wide focuses close.
    private var macro: Bool { context.variant == "macro" && zoom < 0.95 }

    var body: some View {
        let base = CaptureViewpoint(yaw: -24, elevation: 36, distance: macro ? 150 : 260, zoom: zoom * (macro ? 1.6 : 1))
        CaptureStage(context: context, base: base) { size, view in
            VStack {
                if macro {
                    CaptureBadge(Text(context.text("Macro")), systemImage: "camera.macro", tone: .on)
                        .transition(motion.transition(AnyTransition(.blurReplace)))
                }
                Spacer()
                ZoomDial(zoom: $zoom, stops: stops, range: (stops.first ?? 0.5)...8)
            }
            .padding(Tokens.Spacing.l)
            .frame(maxWidth: .infinity)
            .paced(value: macro)
        }
        .onChange(of: context.variant) { zoom = 1 }
    }
}

// MARK: - HUD toggles

/// The overlays a HUD or a hidden menu turns on, drawn over the feed.
private struct HUDState {
    var torch = false
    var grid = true
    var level = false
    var mesh = false
    var depth = false
    var timer = false

    var overlay: CaptureFeed.Overlay { depth ? .depth() : mesh ? .mesh(.quiet) : .none }
}

/// Grid lines, the level and the torch's light, as the HUD's switches ask.
private struct HUDOverlays: View {
    let state: HUDState
    let size: CGSize

    var body: some View {
        ZStack {
            if state.torch {
                RadialGradient(colors: [.white.opacity(0.4), .clear], center: .center, startRadius: 0, endRadius: max(size.width, size.height) * 0.5)
                    .blendMode(.plusLighter)
                    .transition(.opacity)
            }
            if state.grid {
                CaptureGrid()
                    .transition(.opacity)
            }
            if state.level {
                CaptureLevel(roll: 3).transition(.opacity)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct HUDToggles: View {
    let context: EntryContext
    @Binding var state: HUDState

    var body: some View {
        Group {
            Toggle(isOn: $state.torch) { Label(context.text("Torch"), systemImage: state.torch ? "flashlight.on.fill" : "flashlight.off.fill") }
            Toggle(isOn: $state.grid) { Label(context.text("Grid"), systemImage: "squareshape.split.3x3") }
            Toggle(isOn: $state.level) { Label(context.text("Level"), systemImage: "level") }
            Toggle(isOn: $state.mesh) { Label(context.text("Mesh"), systemImage: "cube.transparent") }
            Toggle(isOn: $state.depth) { Label(context.text("Depth View"), systemImage: "square.stack.3d.down.right") }
        }
        .toggleStyle(.glass)
    }
}

private struct HUDTogglesStage: View {
    let context: EntryContext
    @State private var state = HUDState()
    @Environment(\.forgeMotion) private var motion

    var body: some View {
        CaptureStage(context: context, overlay: state.overlay) { size, view in
            HUDOverlays(state: state, size: size)
            GlassEffectContainer(spacing: Tokens.Spacing.s) {
                if context.variant == "column" {
                    VStack(spacing: Tokens.Spacing.s) { HUDToggles(context: context, state: $state) }
                } else {
                    HStack(spacing: Tokens.Spacing.s) { HUDToggles(context: context, state: $state) }
                }
            }
            .padding(Tokens.Spacing.m)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: context.variant == "column" ? .trailing : .top)
            if state.depth {
                DepthLegend(near: Text(context.length(150, fractionDigits: 0)), far: Text(context.length(600, fractionDigits: 0)))
                    .padding(Tokens.Spacing.m)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                    .transition(motion.transition(AnyTransition(.blurReplace)))
            }
        }
        .paced(value: [state.torch, state.grid, state.level, state.mesh, state.depth])
    }
}

// MARK: - Hidden menus

private struct HiddenMenusStage: View {
    let context: EntryContext
    @State private var state = HUDState()
    @State private var open = false
    @State private var mode = "part"
    @State private var zoom = 1.0
    @State private var lensLocked = false
    @State private var units = "mm"
    @State private var recording = false

    var body: some View {
        CaptureStage(context: context, overlay: state.overlay, base: CaptureViewpoint(zoom: zoom)) { size, view in
            HUDOverlays(state: state, size: size)
            VStack(spacing: Tokens.Spacing.m) {
                if context.variant == "disclosure" {
                    CaptureDisclosure(Text(context.text("Controls")), isExpanded: $open) {
                        HUDToggles(context: context, state: $state)
                        Toggle(isOn: $state.timer) { Label(context.text("Timer"), systemImage: "timer") }
                    }
                } else {
                    GlassEffectContainer(spacing: Tokens.Spacing.s) {
                        HStack(spacing: Tokens.Spacing.s) {
                            Toggle(isOn: $state.torch) { Label(context.text("Torch"), systemImage: state.torch ? "flashlight.on.fill" : "flashlight.off.fill") }
                                .toggleStyle(.glass)
                            Spacer()
                            lens
                            more
                        }
                    }
                }
                Spacer()
                FloatingModeSwitch(Text(context.text("Mode")), selection: $mode) { captureModeLabels(context) }
                    .environment(\.colorScheme, .dark)
                    .contextMenu { modeOptions }
            }
            .padding(Tokens.Spacing.l)
            if state.depth {
                DepthLegend(near: Text(context.length(150, fractionDigits: 0)), far: Text(context.length(600, fractionDigits: 0)))
                    .padding(Tokens.Spacing.m)
                    .padding(.bottom, Tokens.Size.hitTarget * 1.5)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
            }
        }
        .paced(value: [state.torch, state.grid, state.level, state.mesh, state.depth])
    }

    /// The lens: a tap steps through the lenses; a long press opens its options.
    private var lens: some View {
        CaptureMoreMenu(Text(context.text("Lens")), systemImage: "camera.aperture", primaryAction: {
            zoom = zoom >= 2 ? 0.5 : zoom * 2
        }) {
            Picker(context.text("Lens"), selection: $zoom) {
                Text(verbatim: "0.5×").tag(0.5)
                Text(verbatim: "1×").tag(1.0)
                Text(verbatim: "2×").tag(2.0)
            }
            Toggle(context.text("Keep This Lens"), systemImage: "lock", isOn: $lensLocked)
        }
    }

    private var more: some View {
        CaptureMoreMenu(Text(context.text("More"))) {
            Section(context.text("Overlays")) {
                Toggle(context.text("Grid"), systemImage: "squareshape.split.3x3", isOn: $state.grid)
                Toggle(context.text("Level"), systemImage: "level", isOn: $state.level)
                Toggle(context.text("Mesh"), systemImage: "cube.transparent", isOn: $state.mesh)
                Toggle(context.text("Depth View"), systemImage: "square.stack.3d.down.right", isOn: $state.depth)
            }
            Picker(selection: $units) {
                Text(context.text("Millimeters")).tag("mm")
                Text(context.text("Inches")).tag("in")
            } label: {
                Label(context.text("Units"), systemImage: "ruler")
            }
            .pickerStyle(.menu)
            Section {
                Toggle(context.text("Record Frames"), systemImage: "record.circle", isOn: $recording)
            }
            Section(context.text(mode == "scan" ? "Scan" : "Part")) { modeOptions }
        }
    }

    /// The current mode's options, both on a long press of the mode switch and in More.
    @ViewBuilder private var modeOptions: some View {
        if mode == "scan" {
            Button(context.text("Flip the Part Over"), systemImage: "arrow.trianglehead.2.clockwise.rotate.90") {}
            Button(context.text("Scan Settings…"), systemImage: "gearshape") {}
        } else {
            Toggle(context.text("Measure from Photos"), systemImage: "ruler", isOn: $state.depth)
            Button(context.text("Part Settings…"), systemImage: "gearshape") {}
        }
    }
}

// MARK: - Tool tray

private struct ToolTrayStage: View {
    let context: EntryContext
    @State private var photos: Int?
    @State private var tool = "measure"
    @State private var scanning = false

    private var count: Int { photos ?? context.count("photos") }

    var body: some View {
        let landscape = context.variant == "landscape"
        CaptureStage(context: context, overlay: context.variant == "scan" ? .mesh(.quiet) : .none,
                     height: landscape ? 340 : 480, width: landscape ? 620 : 460) { size, view in
            let tray = CaptureToolTray(axis: landscape ? .vertical : .horizontal) {
                if context.variant == "scan" {
                    CaptureShutter(Text(context.text("Scan")), isRunning: $scanning, progress: Double(count % 40) / 40)
                } else {
                    CaptureShutter(Text(context.text("Take Photo"))) { photos = count + 1 }
                }
            } leading: {
                toolToggle("import", "Import", systemImage: "photo.on.rectangle")
                toolToggle("measure", "Measure", systemImage: "ruler")
            } trailing: {
                if context.variant == "scan" {
                    toolToggle("flip", "Flip", systemImage: "arrow.trianglehead.2.clockwise.rotate.90")
                    toolToggle("review", "Review", systemImage: "view.3d")
                } else {
                    toolToggle("caliper", "Caliper", systemImage: "textformat.123")
                    toolToggle("depth", "Depth", systemImage: "square.stack.3d.down.right")
                }
            } extra: {
                LastCaptureButton(Text(context.text("Photos")), count: count) {} thumbnail: { CaptureThumbnail(yaw: Double(count) * 12) }
            }
            if landscape {
                tray
                    .padding(Tokens.Spacing.l)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
            } else {
                tray
                    .padding(Tokens.Spacing.l)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            }
        }
        .disabled(context.state == .disabled)
        .task(id: scanning) {
            while scanning, !Task.isCancelled {
                try? await Task.sleep(for: .seconds(0.4))
                if scanning { photos = count + 1 }
            }
        }
    }

    /// One tool in use at a time: choosing a tool turns it on and the one before it off.
    private func toolToggle(_ id: String, _ title: String, systemImage: String) -> some View {
        Toggle(isOn: Binding(get: { tool == id }, set: { if $0 { tool = id } })) {
            Label(context.text(title), systemImage: systemImage)
        }
    }
}
