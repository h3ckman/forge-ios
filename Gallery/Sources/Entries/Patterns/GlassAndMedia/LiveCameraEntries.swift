// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension GlassMediaPatternEntries {
    static let cameraTile = GalleryEntry(
        id: "kit.camera-tile", name: "Camera Tile",
        summary: "A printer's camera as a tile: live or a refreshing still, its name and source, and a Live mark.",
        group: .mediaAndCapture, layer: .pattern, status: .needsReview,
        variants: [Variant("tile", "Tile", note: "Tap the tile and it zooms open into the live view."),
                   Variant("every-state", "Every State"), Variant("grid", "Printer Grid")],
        states: [.full, .loading, .error, .empty],
        controls: [.textLength, .choice("state", "Camera state", CameraState.allCases.map(\.rawValue), initial: CameraState.live.rawValue),
                   .choice("source", "Source", CameraSource.allCases.map(\.rawValue))],
        rules: [22, 33, 36, 38, 41, 42, 43],
        builtFrom: ["CameraTile", "PrintFeed", "LiveMark", "OverlayCapsule", "MediaScrim", "CameraStateMessage", "LazyVGrid",
                    ".fullScreenCover", ".zoomSource(id:in:)", ".zoomTransition(from:in:)", "ContentUnavailableView"],
        usedIn: ["Printer tab", "The remote-start preflight", "A grid of printers (monitor mode, later)"],
        whenToUse: "Wherever a printer's camera shows in a page: a live picture or a still that refreshes, with the camera's name and where it comes from, and Live or the still's age. It's content, so it's solid; tap it to open the live view, which grows out of it.",
        whenNotToUse: "The live view itself (full screen, with controls), or a model's photo (use a card). A camera without a picture keeps its tile and says why, with the one action that helps; never hide it.",
        motion: "The live view zooms out of the tile and shrinks back into it, iOS's own zoom transition; the Live dot pulses; a still crossfades to the next. With Reduce Motion the view fades in and the dot holds still.",
        snippet: """
        Button { open = camera } label: {
            CameraTile(name: Text(camera.name), source: .appleHome, state: .live) {
                CameraFeedView(camera)
            }
        }
        .buttonStyle(.plain)
        .zoomSource(id: camera.id, in: namespace)
        """,
        stage: .inline(minHeight: 300), backdrop: .grouped,
        added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        CameraTileStage(context: context)
    }

    static let liveCamera = GalleryEntry(
        id: "kit.live-camera", name: "Live Camera",
        summary: "The full-screen live view: the print's status on top, zoom, rotate and flip, Snapshot, Share, the print controls.",
        group: .mediaAndCapture, layer: .pattern, status: .needsReview,
        variants: [Variant("live", "Live View"),
                   Variant("controls", "Print Controls", note: "Cancel asks first; the emergency stop shows only for a printer that has one, and asks first too."),
                   Variant("states", "Camera States", note: "Pick a state in Controls: connecting, live, snapshots, offline, no access, only at home."),
                   Variant("grid", "Camera Grid")],
        states: [.full, .loading, .error],
        controls: [.textLength, .choice("state", "Camera state", CameraState.allCases.map(\.rawValue), initial: CameraState.live.rawValue),
                   .choice("camera", "Camera", ["Nozzle cam", "Enclosure", "Shelf camera", "Workshop", "Garage door"]),
                   .toggle("estop", "Has emergency stop")],
        rules: [7, 21, 22, 33, 38, 39, 42, 43, 45],
        builtFrom: ["NavigationStack", ".toolbarTitleMenu", ".navigationSubtitle", "ToolbarItemGroup(placement: .bottomBar)",
                    "ShareLink", "ImageRenderer", ".zoomableMedia(scale:offset:quarterTurns:flipped:)", "PrintStatusOverlay",
                    "MediaScrim", "CameraStateMessage", ".confirmationDialog", "GlassEffectContainer",
                    ".buttonStyle(.glass)", ".sensoryFeedback"],
        usedIn: ["Printer tab", "The live printer page", "Monitor mode (later)"],
        whenToUse: "Watching a print: the camera fills the screen, the print's status sits on a top scrim (the overlay study's camera treatment), and the controls float in glass. Pinch or double-tap to zoom, rotate and flip a camera mounted sideways, switch cameras from the title, take a snapshot and share it. Pause and Cancel are here, with their safety rules.",
        whenNotToUse: "Starting a print (that's the preflight, D-17), or a camera that isn't watching a printer. Apple Home cameras can't be saved from, so Snapshot and Share are off for them, and say why.",
        motion: "The view opens by zooming out of its tile or the tab bar's accessory, and closes back into it. Zoom and pan follow the fingers; rotate and flip turn the picture with a spring; a snapshot flashes once with a haptic. With Reduce Motion rotation and the flash change at once.",
        snippet: """
        LiveCameraView(camera: camera, readout: readout)
            .navigationTitle(camera.name)
            .navigationSubtitle(printer.name)
            .toolbarTitleMenu { Picker("Camera", selection: $cameraID) { … } }
        """,
        stage: .screen,
        added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        LiveCameraStage(context: context)
    }

    static let accessoryLiveView = GalleryEntry(
        id: "kit.accessory-live-view", name: "Accessory to Live View",
        summary: "The print-status capsule in the tab bar's accessory zooms open into the live printer, and closes back into it.",
        group: .navigation, layer: .pattern, status: .needsReview,
        variants: [Variant("expanded", "Above the Bar"), Variant("inline", "Inline, Bar Minimized"),
                   Variant("open", "Opened", note: "Opens the live printer as it appears; swipe down or Done shrinks it back into the accessory.")],
        states: [.full, .empty],
        controls: [.textLength, .toggle("camera", "Camera on the live page", true)],
        rules: [4, 6, 7, 38, 39, 42],
        builtFrom: ["TabView", ".statusAccessory", "AccessoryStatus", ".minimizesTabBarOnScroll()", ".fullScreenCover",
                    ".zoomSource(id:in:)", ".zoomTransition(from:in:)", "PrintStatusOverlay", ".contentTransition(.numericText(value:))"],
        usedIn: ["Thingforge's whole shell"],
        whenToUse: "A running print while you use the rest of the app: the accessory shows its progress above the bar, and less beside the minimized bar; tap it and the live printer grows out of it, as Music's mini player opens into Now Playing.",
        whenNotToUse: "Anything that finishes on its own or doesn't need watching; use a banner or a notification. With nothing printing the accessory goes away and the pages keep their place.",
        motion: "iOS's zoom transition: the live page grows out of the accessory and shrinks back into it, following your finger as you swipe down. Progress fills and numbers roll. With Reduce Motion the page fades in and out.",
        snippet: """
        TabView { … }
            .statusAccessory {
                Button { showsLive = true } label: {
                    AccessoryStatus(systemImage: "printer.fill", title: Text(printer.name),
                                    detail: Text("42% · 1 h 12 min"), progress: 0.42)
                }
                .zoomSource(id: "print", in: namespace)
            }
            .fullScreenCover(isPresented: $showsLive) {
                LivePrinter().zoomTransition(from: "print", in: namespace)
            }
        """,
        stage: .screen,
        added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        AccessoryLiveViewStage(context: context)
    }

    static let cameraSources = GalleryEntry(
        id: "kit.camera-sources", name: "Camera Source Picker",
        summary: "Choose a printer's camera from This Printer, Apple Home, On This Network or By Address.",
        group: .mediaAndCapture, layer: .pattern, status: .needsReview,
        variants: [Variant("picker", "Source Picker"), Variant("address", "By Address"), Variant("searching", "Searching")],
        states: [.full, .loading, .empty, .error, .disabled],
        controls: [.textLength, .toggle("previews", "Live previews", true)],
        rules: [8, 17, 22, 26, 36, 43, 44],
        builtFrom: ["List", "Section", "Picker", ".pickerStyle(.inline)", "IconTile", "PrintFeed", "TextField", ".keyboardType(.URL)", ".textContentType(.URL)",
                    "ProgressView", "UIApplication.openSettingsURLString"],
        usedIn: ["Printer settings › Camera", "Add a camera"],
        whenToUse: "Linking a camera to a printer, from wherever it already lives: the printer's own camera through its connector, Apple Home, a camera found on the network, or a stream at an address. Each source says what it can do (a live view, snapshots, away from home).",
        whenNotToUse: "Switching between linked cameras while watching (that's the live view's title menu). Never ask for Local Network or Apple Home access before the person opens this; say why first (rule 26).",
        motion: "Sources found on the network slide into their section as they answer; the checkmark moves with the selection. With Reduce Motion they appear at once.",
        snippet: """
        List {
            Section("This Printer") {
                Picker("This Printer", selection: $camera) {
                    ForEach(printerCameras) { CameraRow($0).tag(Optional($0.id)) }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            }
            Section("Apple Home") { … }
            Section("On This Network") { … }
            Section("By Address") {
                TextField("Stream or snapshot address", text: $address)
                    .keyboardType(.URL)
            }
        }
        """,
        stage: .fill(minHeight: 620),
        added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        CameraSourcesStage(context: context)
    }
}

// MARK: - Helpers

extension EntryContext {
    /// The sample cameras, one per sample printer.
    var glassMediaCameras: [Samples.Camera] { Samples.glassMediaCameras(conditions) }

    /// The camera state the Controls ask for, or the entry state's: Loading connects, Error is
    /// offline.
    var glassMediaCameraState: CameraState {
        switch state {
        case .loading: .connecting
        case .error: .offline
        default: isOffline ? .offline : (CameraState(rawValue: choice("state")) ?? .live)
        }
    }

    /// "3 s ago": how old a still is.
    func glassMediaAge(_ seconds: Int) -> Text {
        Text("\(Duration.seconds(seconds).formatted(.units(allowed: [.seconds, .minutes], width: .narrow))) ago")
    }
}

// MARK: - The live view

/// The full-screen live view of one printer's cameras, with the print's status on top.
struct GlassMediaLiveView: View {
    let context: EntryContext
    let cameras: [Samples.Camera]
    /// The state to show instead of each camera's own.
    var state: CameraState?
    var showsPrintControls = true
    var showsEmergencyStop = false
    var close: (() -> Void)?
    @State private var cameraID: String
    @State private var scale = 1.0
    @State private var offset = CGSize.zero
    @State private var turns = 0
    @State private var flipped = false
    @State private var paused = false
    @State private var confirmsCancel = false
    @State private var confirmsEmergencyStop = false
    @State private var flashes = 0
    @State private var snapshots = 0
    @State private var shared: Image?
    @Environment(\.forgeMotion) private var motion

    init(context: EntryContext, cameras: [Samples.Camera], startingAt id: String? = nil, state: CameraState? = nil,
         showsPrintControls: Bool = true, showsEmergencyStop: Bool = false, close: (() -> Void)? = nil) {
        self.context = context
        self.cameras = cameras
        self.state = state
        self.showsPrintControls = showsPrintControls
        self.showsEmergencyStop = showsEmergencyStop
        self.close = close
        _cameraID = State(initialValue: id ?? cameras.first?.id ?? "")
    }

    private var camera: Samples.Camera? { cameras.first { $0.id == cameraID } ?? cameras.first }
    private var shownState: CameraState { state ?? camera?.state ?? .offline }

    var body: some View {
        NavigationStack {
            ZStack {
                picture
                // The edges darken under the bars and controls (the overlay study's camera treatment).
                VStack(spacing: 0) {
                    MediaScrim(.top, strength: 0.5).frame(height: Tokens.Size.hitTarget * 3)
                    Spacer(minLength: 0)
                    MediaScrim(.bottom).frame(height: Tokens.Size.hitTarget * 4)
                }
                .ignoresSafeArea()
                VStack(spacing: 0) {
                    if shownState.showsPicture {
                        PrintStatusOverlay(context.glassMediaReadout(paused: paused))
                            .contentTransition(.numericText())
                    }
                    Spacer(minLength: 0)
                }
                Color.white
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                    .keyframeAnimator(initialValue: 0.0, trigger: flashes) { white, opacity in
                        white.opacity(opacity)
                    } keyframes: { _ in
                        MoveKeyframe(1)
                        LinearKeyframe(0, duration: motion.duration(Tokens.Motion.Duration.slow))
                    }
            }
            .safeAreaInset(edge: .bottom) {
                if showsPrintControls { printControls.padding(Tokens.Spacing.m) }
            }
            .background(Color.black)
            .navigationTitle(Text(camera.map { context.text($0.name) } ?? ""))
            .navigationSubtitle(Text(camera.map { context.text($0.printer) } ?? ""))
            .navigationBarTitleDisplayMode(.inline)
            .toolbarTitleMenu { cameraPicker }
            .toolbar { toolbar }
        }
        .environment(\.colorScheme, .dark)
        .sensoryFeedback(.impact(weight: .medium), trigger: snapshots)
        .task(id: cameraID) { shared = Self.render(camera) }
    }

    @ViewBuilder private var picture: some View {
        Color.black
            .overlay {
                if let camera {
                    camera.feed
                        .aspectRatio(16 / 9, contentMode: .fill)
                        .blur(radius: shownState.showsPicture ? 0 : Tokens.Spacing.xl)
                        .opacity(shownState.showsPicture ? 1 : 0.4)
                        .zoomableMedia(scale: $scale, offset: $offset, quarterTurns: turns, flipped: flipped)
                        .allowsHitTesting(shownState.showsPicture)
                }
            }
            .clipped()
            .ignoresSafeArea()
            .overlay {
                if !shownState.showsPicture { CameraStateMessage(shownState) {} }
            }
            .accessibilityIdentifier(context.id("picture"))
    }

    private var cameraPicker: some View {
        Picker(selection: $cameraID) {
            ForEach(cameras) { camera in
                Label { Text(context.text(camera.name)) } icon: { Image(systemName: camera.source.systemImage) }
                    .tag(camera.id)
            }
        } label: {
            Text("Camera")
        }
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        if let close {
            ToolbarItem(placement: .cancellationAction) {
                Button(role: .close, action: close)
            }
        }
        ToolbarItemGroup(placement: .secondaryAction) {
            Section {
                Button { turns -= 1 } label: { Label("Rotate Left", systemImage: "rotate.left") }
                Button { turns += 1 } label: { Label("Rotate Right", systemImage: "rotate.right") }
                Toggle(isOn: $flipped) { Label("Flip", systemImage: "arrow.left.and.right.righttriangle.left.righttriangle.right") }
            }
            Section {
                Button { withAnimation(motion.resolveMovement(.forge())) { scale = 1; offset = .zero } } label: {
                    Label("Actual Size", systemImage: "arrow.down.right.and.arrow.up.left")
                }
                .disabled(scale <= 1.01)
            }
        }
        ToolbarItemGroup(placement: .bottomBar) {
            Button { snapshot() } label: { Label("Snapshot", systemImage: "camera") }
                .disabled(!canKeep)
                .accessibilityHint(keepsHint)
            if let shared, canKeep {
                ShareLink(item: shared, preview: SharePreview(Text(camera.map { context.text($0.name) } ?? ""), image: shared))
            } else {
                Button {} label: { Label("Share", systemImage: "square.and.arrow.up") }
                    .disabled(true)
                    .accessibilityHint(keepsHint)
            }
        }
        ToolbarSpacer(.flexible, placement: .bottomBar)
        ToolbarItem(placement: .bottomBar) {
            Button { turns += 1 } label: { Label("Rotate", systemImage: "rotate.right") }
        }
    }

    private var canKeep: Bool { shownState.showsPicture && (camera?.source.keepsImages ?? false) }

    private var keepsHint: Text {
        camera?.source.keepsImages == false ? Text("Apple Home cameras can be watched here, but pictures can't be saved from them.")
                                            : Text("")
    }

    private func snapshot() {
        snapshots += 1
        guard !motion.reduced else { return }
        flashes += 1
    }

    @MainActor private static func render(_ camera: Samples.Camera?) -> Image? {
        guard let camera else { return nil }
        let renderer = ImageRenderer(content: PrintFeed(subject: camera.subject, lighting: camera.lighting, moment: PrintFeed.stillMoment,
                                                        label: camera.name.uppercased())
            .frame(width: 640, height: 360))
        return renderer.uiImage.map(Image.init(uiImage:))
    }

    private var printControls: some View {
        GlassEffectContainer(spacing: Tokens.Spacing.s) {
            HStack(spacing: Tokens.Spacing.s) {
                Button { paused.toggle() } label: {
                    Label(paused ? "Resume" : "Pause", systemImage: paused ? "play.fill" : "pause.fill")
                        .contentTransition(.symbolEffect(.replace))
                }
                .buttonStyle(.glass)
                .controlSize(.large)
                .sensoryFeedback(.impact(weight: .light), trigger: paused)
                Button(role: .destructive) { confirmsCancel = true } label: {
                    Label("Cancel Print", systemImage: "xmark")
                }
                .buttonStyle(.glass)
                .controlSize(.large)
                .confirmationDialog("Cancel this print?", isPresented: $confirmsCancel, titleVisibility: .visible) {
                    Button("Cancel Print", role: .destructive) {}
                } message: {
                    Text("The part on the bed can't be finished, and the printer cools down.")
                }
                if showsEmergencyStop {
                    Button(role: .destructive) { confirmsEmergencyStop = true } label: {
                        Label("Emergency Stop", systemImage: "exclamationmark.octagon.fill")
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.glass)
                    .controlSize(.large)
                    .confirmationDialog("Stop the printer now?", isPresented: $confirmsEmergencyStop, titleVisibility: .visible) {
                        Button("Emergency Stop", role: .destructive) {}
                    } message: {
                        Text("Heaters and motors stop at once, and the printer needs a restart after.")
                    }
                }
            }
        }
        .disabled(!shownState.showsPicture && shownState != .snapshots)
    }
}

// MARK: - Camera tile

/// A camera grid's narrowest column: doubled at the accessibility text sizes, as
/// `CardSize.minimumWidth(for:)` does, so the tiles reflow to fewer, wider columns (rule 44).
private func glassMediaTileMinimum(_ width: CGFloat, _ typeSize: DynamicTypeSize) -> CGFloat {
    width * (typeSize.isAccessibilitySize ? 2 : 1)
}

private struct CameraTileStage: View {
    let context: EntryContext
    @State private var open: Samples.Camera?
    @Namespace private var zoom
    @Environment(\.dynamicTypeSize) private var typeSize

    private var chosen: Samples.Camera {
        let base = context.glassMediaCameras.first ?? Samples.glassMediaCameras(SampleConditions())[0]
        let source = CameraSource(rawValue: context.choice("source")) ?? base.source
        return Samples.Camera(id: base.id, name: base.name, printer: base.printer, source: source,
                              state: context.glassMediaCameraState, subject: base.subject, lighting: base.lighting,
                              stillAge: 3)
    }

    var body: some View {
        Group {
            if context.state == .empty || context.glassMediaCameras.isEmpty {
                ContentUnavailableView {
                    Label(context.text("No Camera"), systemImage: "web.camera")
                } description: {
                    Text(context.text("Link a camera from this printer, Apple Home, your network or an address."))
                } actions: {
                    Button(context.text("Add Camera")) {}.buttonStyle(.bordered)
                }
            } else {
                switch context.variant {
                case "every-state":
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: glassMediaTileMinimum(240, typeSize)), spacing: Tokens.Spacing.m)], spacing: Tokens.Spacing.m) {
                        ForEach(CameraState.allCases) { state in
                            tile(Samples.Camera(id: "state-\(state.rawValue)", name: chosen.name, printer: chosen.printer,
                                                source: chosen.source, state: state, subject: chosen.subject,
                                                lighting: chosen.lighting, stillAge: 3))
                        }
                    }
                case "grid":
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: glassMediaTileMinimum(240, typeSize)), spacing: Tokens.Spacing.m)], spacing: Tokens.Spacing.m) {
                        ForEach(context.glassMediaCameras) { tile($0, named: $0.printer) }
                    }
                default:
                    tile(chosen).frame(maxWidth: 520)
                }
            }
        }
        .frame(maxWidth: 900)
        .fullScreenCover(item: $open) { camera in
            GlassMediaLiveView(context: context, cameras: [camera] + context.glassMediaCameras.filter { $0.printer == camera.printer && $0.id != camera.id },
                               close: { open = nil })
                .zoomTransition(from: camera.id, in: zoom)
        }
    }

    private func tile(_ camera: Samples.Camera, named name: String? = nil) -> some View {
        Button { open = camera } label: {
            CameraTile(name: Text(context.text(name ?? camera.name)), source: camera.source, state: camera.state,
                       age: camera.stillAge.map(context.glassMediaAge)) {
                camera.feed
            }
        }
        .buttonStyle(.plain)
        .zoomSource(id: camera.id, in: zoom)
        .accessibilityHint(Text("Opens the live view."))
        .accessibilityIdentifier(context.id("tile.\(camera.id)"))
    }
}

// MARK: - Live camera

private struct LiveCameraStage: View {
    let context: EntryContext
    @State private var open: Samples.Camera?
    @Namespace private var zoom
    @Environment(\.dynamicTypeSize) private var typeSize

    private var cameras: [Samples.Camera] {
        let all = context.glassMediaCameras
        guard let first = all.first(where: { $0.name == context.choice("camera") }) else { return all }
        return [first] + all.filter { $0.id != first.id }
    }

    private var forcedState: CameraState? {
        switch context.state {
        case .loading: .connecting
        case .error: .offline
        default: context.variant == "states" || context.isOffline ? context.glassMediaCameraState : nil
        }
    }

    var body: some View {
        if context.variant == "grid" {
            grid
        } else {
            GlassMediaLiveView(context: context, cameras: cameras, state: forcedState,
                               showsPrintControls: context.variant == "controls",
                               showsEmergencyStop: context.flag("estop"))
        }
    }

    private var grid: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: glassMediaTileMinimum(260, typeSize)), spacing: Tokens.Spacing.m)], spacing: Tokens.Spacing.m) {
                    ForEach(context.glassMediaCameras) { camera in
                        Button { open = camera } label: {
                            CameraTile(name: Text(context.text(camera.printer)), source: camera.source,
                                       state: forcedState ?? camera.state, age: camera.stillAge.map(context.glassMediaAge)) {
                                camera.feed
                            }
                        }
                        .buttonStyle(.plain)
                        .zoomSource(id: camera.id, in: zoom)
                    }
                }
                .padding(Tokens.Spacing.l)
            }
            .navigationTitle(context.text("Cameras"))
            .background(Backdrop.groupedBackground)
        }
        .fullScreenCover(item: $open) { camera in
            GlassMediaLiveView(context: context, cameras: [camera], state: forcedState, close: { open = nil })
                .zoomTransition(from: camera.id, in: zoom)
        }
    }
}

// MARK: - Accessory to live view

private struct AccessoryLiveViewStage: View {
    let context: EntryContext
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.presentsOnAppear) private var presentsOnAppear
    @Environment(\.isGalleryThumbnail) private var isThumbnail
    @Environment(\.isGallerySnapshot) private var isSnapshot
    @Environment(\.forgeMotion) private var motion
    @State private var tab = 3
    @State private var position = ScrollPosition(edge: .top)
    @State private var progress = 0.42
    @State private var showsLive = false
    @Namespace private var zoom

    private var printer: Samples.Printer { context.printers.first ?? Samples.printers[0] }
    private var printing: Bool { context.state == .full && !context.isOffline && !context.printers.isEmpty }

    var body: some View {
        TabView(selection: $tab) {
            Tab(value: 0) { page(seed: 0) } label: { Label(context.text("Discover"), systemImage: "safari") }
            Tab(value: 1) { page(seed: 2) } label: { Label(context.text("Create"), systemImage: "plus.square.on.square") }
            Tab(value: 2) { page(seed: 4) } label: { Label(context.text("Library"), systemImage: "books.vertical") }
            Tab(value: 3) { page(seed: 1) } label: { Label(context.text("Printer"), systemImage: "printer") }
        }
        .minimizesTabBarOnScroll()
        .statusAccessory(isEnabled: printing) {
            Button { showsLive = true } label: {
                AccessoryStatus(systemImage: "printer.fill", title: Text(context.text(printer.name)),
                                detail: Text("\(Text(progress, format: .percent.precision(.fractionLength(0)))) · \(Text(timeLeft))"),
                                inlineDetail: Text(progress, format: .percent.precision(.fractionLength(0))),
                                progress: progress, attention: AccessoryStatus.Attention(ongoing: true))
                    .contentTransition(.numericText(value: progress))
            }
            .buttonStyle(.plain)
            .zoomSource(id: "accessory", in: zoom)
            .accessibilityHint(Text("Opens the live printer."))
            .accessibilityIdentifier(context.id("accessory"))
        }
        .fullScreenCover(isPresented: $showsLive) {
            livePage.zoomTransition(from: "accessory", in: zoom)
        }
        .task(id: context.variant) {
            if presentsOnAppear, context.variant == "open", printing { showsLive = true }
            guard !isThumbnail, !isSnapshot else { return }
            if context.variant == "inline" {
                try? await Task.sleep(for: .milliseconds(600))
                withAnimation(motion.resolveMovement(.forge())) { position.scrollTo(y: 600) }
            }
            while !Task.isCancelled, motion.speed > 0 {
                try? await Task.sleep(for: .seconds(motion.duration(2)))
                withAnimation(motion.resolve(.forge())) { progress = progress >= 0.99 ? 0.05 : progress + 0.01 }
            }
        }
    }

    private var timeLeft: String {
        Duration.seconds(Int((1 - progress) * 124) * 60).formatted(.units(allowed: [.hours, .minutes], width: .narrow))
    }

    @ViewBuilder private var livePage: some View {
        if context.flag("camera") {
            GlassMediaLiveView(context: context, cameras: context.glassMediaCameras.filter { $0.printer == printer.name },
                               close: { showsLive = false })
        } else {
            NavigationStack {
                List {
                    Section {
                        ProgressView(value: progress) {
                            Text(context.text(printer.job ?? "tower.3mf"))
                        } currentValueLabel: {
                            Text(progress, format: .percent.precision(.fractionLength(0)))
                        }
                    }
                    Section {
                        LabeledContent(context.text("Nozzle"), value: context.temperature(Double(printer.nozzle)))
                        LabeledContent(context.text("Bed"), value: context.temperature(Double(printer.bed)))
                        LabeledContent(context.text("Time left"), value: timeLeft)
                    }
                }
                .navigationTitle(context.text(printer.name))
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button(role: .close) { showsLive = false } }
                }
            }
        }
    }

    /// With nothing printing there's no accessory, so the Printer tab, where the stage opens,
    /// says what's missing: above the bar, the status; opened, the live page it would open.
    private var nothingPrinting: some View {
        ContentUnavailableView {
            if context.variant == "open" {
                Label(context.text("No Live Print to Open"), systemImage: "play.slash")
            } else {
                Label(context.text("Nothing Printing"), systemImage: "printer")
            }
        } description: {
            if context.variant == "open" {
                Text(context.text("The live printer opens from the print status above the tab bar, which shows once a print starts."))
            } else {
                Text(context.text("When a print starts, its progress shows above the tab bar, and beside it once the bar shrinks."))
            }
        }
    }

    @ViewBuilder private func page(seed: Int) -> some View {
        if seed == 1 && !printing {
            NavigationStack {
                nothingPrinting
                    .navigationTitle(context.text("Printer"))
            }
        } else {
            models(seed: seed)
        }
    }

    private var sampleRowLayout: AnyLayout {
        typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: Tokens.Spacing.s))
                                     : AnyLayout(HStackLayout(spacing: Tokens.Spacing.m))
    }

    private func models(seed: Int) -> some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: Tokens.Spacing.m) {
                    ForEach(0..<24, id: \.self) { index in
                        let model = Samples.models[(index + seed) % Samples.models.count]
                        // The tile goes above the words at the accessibility sizes (UI-44).
                        sampleRowLayout {
                            IconTile(systemImage: model.systemImage, color: model.color)
                            VStack(alignment: .leading) {
                                Text(context.text(model.name)).font(.body)
                                Text(context.text(model.author)).font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .inCard(padding: Tokens.Spacing.m, cornerRadius: Tokens.Radius.l)
                    }
                }
                .padding(Tokens.Spacing.l)
            }
            .scrollPosition($position)
            .background(Backdrop.groupedBackground)
            .navigationTitle(context.text(seed == 1 ? "Printer" : "Library"))
        }
    }
}

// MARK: - Camera sources

private struct CameraSourcesStage: View {
    let context: EntryContext
    @State private var selection: String?
    @State private var address = ""
    @State private var tested = false
    @Environment(\.openURL) private var openURL

    init(context: EntryContext) {
        self.context = context
        _selection = State(initialValue: context.glassMediaCameras.first?.id)
        if context.variant == "address" {
            _address = State(initialValue: "http://printer.local/webcam/?action=stream")
            _tested = State(initialValue: true)
        }
    }

    private var searching: Bool { context.variant == "searching" || context.state == .loading }

    var body: some View {
        List {
            ForEach([CameraSource.thisPrinter, .appleHome, .network], id: \.self) { source in
                Section {
                    sourceRows(source)
                } header: {
                    Text(source.name)
                } footer: {
                    footer(source)
                }
            }
            Section {
                TextField(context.text("Stream or snapshot address"), text: $address)
                    .keyboardType(.URL)
                    .textContentType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Button(context.text("Test Address")) { tested = true }
                    .disabled(address.isEmpty)
                if tested, !address.isEmpty {
                    picker(.address, [Samples.Camera(id: "address", name: context.text("MJPEG stream"),
                                                     printer: context.text("1280 × 720 · Snapshots too"), source: .address,
                                                     state: .live, subject: .bin, lighting: .cool, stillAge: nil)])
                }
            } header: {
                Text(CameraSource.address.name)
            } footer: {
                Text(context.text("Any MJPEG stream or JPEG snapshot address: an IP camera, go2rtc, Frigate, Home Assistant or the printer's own webcam."))
            }
        }
        .disabled(context.state == .disabled)
        .paced(.forge(), value: selection)
        .accessibilityIdentifier(context.id("list"))
    }

    private func cameras(_ source: CameraSource) -> [Samples.Camera] {
        guard context.state != .empty else { return [] }
        return context.glassMediaCameras.filter { $0.source == source }
    }

    @ViewBuilder private func sourceRows(_ source: CameraSource) -> some View {
        if source == .network, context.state == .error {
            Label { Text(context.text("Thingforge can't look on this network.")) } icon: { Image(systemName: "network.slash") }
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
        } else if source == .network, searching {
            Label { Text(context.text("Looking on this network…")) } icon: { ProgressView() }
        } else if cameras(source).isEmpty {
            Text(context.text(source == .appleHome ? "No cameras in your home." : "None found."))
                .foregroundStyle(.secondary)
        } else {
            picker(source, cameras(source))
        }
    }

    /// One source's cameras as an inline picker. Every source's picker shares the one
    /// selection, so iOS draws the checkmark and the selected trait.
    private func picker(_ source: CameraSource, _ cameras: [Samples.Camera]) -> some View {
        Picker(selection: $selection) {
            ForEach(cameras) { row($0) }
        } label: {
            Text(source.name)
        }
        .pickerStyle(.inline)
        .labelsHidden()
    }

    private func row(_ camera: Samples.Camera) -> some View {
        HStack(spacing: Tokens.Spacing.m) {
            IconTile(systemImage: camera.source.systemImage, color: camera.source.color, size: .small)
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(context.text(camera.name)).font(.body)
                Text(context.text(camera.printer)).font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer(minLength: Tokens.Spacing.s)
            if context.flag("previews") {
                Group {
                    if camera.state.showsPicture { camera.feed } else { Color.black.overlay { Image(systemName: camera.state.systemImage).foregroundStyle(.white.opacity(0.7)) } }
                }
                .frame(width: Tokens.Size.thumbnail * 1.6, height: Tokens.Size.thumbnail * 0.9)
                .clipShape(.rect(cornerRadius: Tokens.Radius.s))
                .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(Text(camera.state.title))
        .tag(Optional(camera.id))
    }

    @ViewBuilder private func footer(_ source: CameraSource) -> some View {
        switch source {
        case .thisPrinter: Text(context.text("The printer's own webcam, through its connection. Live, with snapshots."))
        case .appleHome: Text(context.text("Apple Home cameras stay on this device, and away from home they come through your home hub. Thingforge can show them, but can't save pictures from them."))
        case .network: Text(context.text("Cameras that announce themselves on your Wi-Fi. Thingforge asks for Local Network access the first time you look."))
        case .address: EmptyView()
        }
    }
}
