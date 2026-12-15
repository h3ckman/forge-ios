// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

// The states a camera can be in, the permission primer before iOS asks, and the pieces combined
// into a capture screen (`docs/plans/gallery-capture.md` §2, "States").

extension CaptureEntries {
    static let states = GalleryEntry(
        id: "kit.capture-states", name: "Capture States",
        summary: "Starting, tracking limited, low light, a warm phone, interrupted, saving, no LiDAR, no camera, camera off.",
        group: .mediaAndCapture, layer: .pattern, status: .needsReview,
        variants: [Variant("starting", "Starting"), Variant("tracking", "Tracking Limited"), Variant("low-light", "Low Light"),
                   Variant("warm", "Warm Phone"), Variant("interrupted", "Interrupted"), Variant("saving", "Saving"),
                   Variant("no-lidar", "No LiDAR", note: "The fallback: a card beside the part gives the scale."),
                   Variant("no-camera", "No Camera"), Variant("denied", "Camera Off")],
        controls: [.textLength, .captureFeed, .choice("reason", "Tracking reason", ["Starting Up", "Moving Fast", "Plain Surface", "Too Dark"])],
        rules: [48, 22, 26, 23, 42, 39, 21],
        builtFrom: ["ContentUnavailableView", "CoachingCapsule", "CaptureBadge", "CaptureShutter", "ProgressView",
                    ".blur(radius:)", ".buttonStyle(.glassProminent)", ".symbolEffect(.pulse)", "CaptureScene.project(_:from:in:)"],
        usedIn: ["Create"],
        whenToUse: "Every state the camera can be in, each saying what's happening and the one thing to do. Problems the person can fix coach over the running feed; ones that stop the camera use `ContentUnavailableView` on the dark surface, with what still works without a camera (D-36) and, when it's off, the privacy line (rule 26).",
        whenNotToUse: "Not alerts for any of these, and never a blank black screen.",
        motion: "The feed cross-fades in as the camera starts and blurs when it stops; badges bounce in. With Reduce Motion they fade.",
        snippet: """
        ContentUnavailableView {
            Label("Camera is off", systemImage: "video.slash.fill")
        } description: {
            Text("Thingforge uses the camera only while you measure or scan. Photos stay on this iPhone.")
        } actions: {
            Button("Open Settings") { openSettings() }.buttonStyle(.glassProminent)
        }
        .captureSurface()
        """,
        stage: .inline(minHeight: 480), backdrop: .plain, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        StatesStage(context: context)
    }

    static let permissionPrimer = GalleryEntry(
        id: "kit.camera-permission-primer", name: "Camera Permission Primer",
        summary: "Before iOS asks: what the camera is for and what stays on the device.",
        group: .mediaAndCapture, layer: .pattern, status: .needsReview,
        variants: [Variant("part", "For a Part"), Variant("scan", "For a Scan")],
        states: [.full, .error],
        controls: [.textLength],
        rules: [26, 48, 23, 24, 36, 8],
        builtFrom: ["WhatsNewSheet", "WhatsNewSheet.Hero", "WhatsNewSheet.Feature", "WhatsNewSheet.Note", "FlowAction",
                    "ContentUnavailableView", "CameraPlaceholder", ".captureSurface()"],
        usedIn: ["Create, the first time the camera opens"],
        whenToUse: "The first time a feature needs the camera: the flow template's hero, what the camera does here, the privacy note (rule 26), Continue and Not Now. Continue hands over to iOS's own alert, which we never draw; Not Now leaves everything that works without a camera.",
        whenNotToUse: "Not at launch or before the person reaches the camera; not again once iOS has asked (show Camera Off from Capture States instead).",
        motion: "The hero's symbols take turns and the rows reveal in order, as in What's New. With Reduce Motion the hero stays on its first symbol and the rows appear at once.",
        snippet: """
        WhatsNewSheet(title: Text("Measure with the camera"), hero: .init(systemImages: […], color: .gray),
                      features: features, note: .init(Text("Photos and depth stay on this iPhone…"), systemImage: "hand.raised.fill"),
                      openTitle: Text("Open"), continueTitle: Text("Continue"),
                      secondary: FlowAction(Text("Not Now")) { skip() }) {
            AVCaptureDevice.requestAccess(for: .video) { … }
        }
        .captureSurface()
        """,
        stage: .screen, backdrop: .plain, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        PermissionPrimerStage(context: context)
    }

    static let captureScreen = GalleryEntry(
        id: "kit.capture-screen", name: "Capture Screen",
        summary: "The pieces together: badges, the HUD, coaching, overlays, zoom, the mode switch and the tray.",
        group: .mediaAndCapture, layer: .pattern, status: .needsReview,
        variants: [Variant("part", "Part"), Variant("scan", "Scan"), Variant("measuring", "Measuring")],
        states: [.full, .loading, .disabled],
        controls: [.captureFeed, .choice("switch", "Mode switch", ["Segmented", "Strip"]),
                   .choice("menus", "Hidden menus", ["More", "Disclosure"]), .captureDrift],
        rules: [48, 33, 7, 30, 32, 42, 43, 3, 39],
        builtFrom: ["CaptureFeed", "CaptureTopBar", "CaptureBadge", "CaptureMoreMenu", "CaptureDisclosure", "CoachingCapsule", "GuideFrame",
                    "CoverageRing", "MeasurementCallout", "ZoomDial", "FloatingModeSwitch", "CaptureModeStrip", "CaptureToolTray",
                    "CaptureShutter", "LastCaptureButton", "GlassEffectContainer"],
        usedIn: ["Create"],
        whenToUse: "How a capture screen goes together, from the bottom up: the feed, its overlays, then the glass control layer. Switch the mode switch and the hidden menus to compare the candidates in place.",
        whenNotToUse: "Not a screen to copy whole: Create builds its own from these pieces through 05's tool registry.",
        motion: "Each piece moves as its own entry says. With Reduce Motion everything changes in place.",
        snippet: """
        ZStack {
            CaptureFeed(overlay: .mesh(.quiet))      // the camera, in the app
            overlays                                  // projected from the world
            VStack { hud; coaching; Spacer(); zoom; modeSwitch; tray }
        }
        .captureSurface()
        """,
        stage: .inline(minHeight: 720), backdrop: .plain, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        CaptureScreenStage(context: context)
    }
}

// MARK: - States

private struct StatesStage: View {
    let context: EntryContext
    @State private var started = false
    @State private var torch = false
    @Environment(\.isGallerySnapshot) private var isSnapshot
    @Environment(\.forgeMotion) private var motion

    private var condition: CaptureFeed.Condition {
        switch context.variant {
        case "low-light": torch ? .daylight : .dim
        case "tracking":
            switch context.choice("reason") {
            case "Moving Fast": .motionBlur
            case "Too Dark": .dim
            default: .daylight
            }
        default: .daylight
        }
    }

    private var stopsCamera: Bool { ["no-camera", "denied"].contains(context.variant) }

    var body: some View {
        CaptureStage(context: context, condition: condition) { size, view in
            content(size: size, view: view)
        }
        .blur(radius: blur)
        .overlay {
            if stopsCamera {
                unavailable.captureSurface()
            } else if context.variant == "interrupted" {
                unavailable.environment(\.colorScheme, .dark)
            }
        }
        .clipShape(.rect(cornerRadius: Tokens.Radius.xl))
        .task(id: context.variant) {
            started = false
            guard context.variant == "starting", !isSnapshot else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(max(1, motion.duration(2.2))))
                withAnimation(motion.resolve(.forge(duration: Tokens.Motion.Duration.slow))) { started.toggle() }
            }
        }
    }

    private var blur: Double {
        switch context.variant {
        case "starting": started ? 0 : Tokens.Spacing.l
        case "interrupted": Tokens.Spacing.xl
        default: 0
        }
    }

    @ViewBuilder private func content(size: CGSize, view: CaptureViewpoint) -> some View {
        switch context.variant {
        case "starting":
            VStack {
                Spacer()
                if !started {
                    ProgressView(context.text("Starting the camera"))
                        .controlSize(.large)
                        .transition(.opacity)
                }
                Spacer()
                CaptureShutter(Text(context.text("Take Photo"))) {}
                    .disabled(!started)
            }
            .padding(Tokens.Spacing.l)
            .frame(maxWidth: .infinity)
        case "tracking":
            coachingWith(badge: CaptureBadge(Text(context.text("Tracking limited")), systemImage: "location.slash", tone: .caution),
                         hint: trackingHint)
        case "low-light":
            VStack {
                if !torch {
                    coachingWith(badge: CaptureBadge(Text(context.text("Low light")), systemImage: "moon.fill", tone: .caution), hint: .named("light"))
                        .transition(.blurReplace)
                }
                Spacer()
                Toggle(isOn: $torch) {
                    Label(context.text("Torch"), systemImage: torch ? "flashlight.on.fill" : "flashlight.off.fill")
                }
                .toggleStyle(.hud)
                .symbolEffect(.pulse, options: .repeating, isActive: !motion.reduced && !torch)
                .padding(Tokens.Spacing.l)
            }
        case "warm":
            coachingWith(badge: CaptureBadge(Text(context.text("Phone is warm")), systemImage: "thermometer.high", tone: .caution),
                         hint: CaptureHint(id: "warm", text: "Mesh off while it cools", long: "The mesh is off until the phone cools down; measuring still works",
                                           systemImage: "cube.transparent", tone: .caution))
        case "saving":
            VStack(spacing: Tokens.Spacing.s) {
                Spacer()
                CaptureShutter(Text(context.text("Take Photo")), isBusy: true, progress: 24.0 / 36) {}
                Text(context.text("Saving 24 of 36 photos", long: "Saving 24 of 36 photos to the project"))
                    .textRole(.caption)
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            .padding(Tokens.Spacing.l)
            .frame(maxWidth: .infinity)
        case "no-lidar":
            noLiDAR(size: size, view: view)
        default:
            EmptyView()
        }
    }

    private var trackingHint: CaptureHint {
        switch context.choice("reason") {
        case "Moving Fast": .named("slow")
        case "Plain Surface": CaptureHint(id: "detail", text: "Aim at something with detail", long: "Aim at something with more detail, like the edge of the mat",
                                          systemImage: "square.grid.3x3.topleft.filled", tone: .caution)
        case "Too Dark": .named("light")
        default: CaptureHint(id: "init", text: "Move the phone slowly", long: "Move the phone slowly from side to side to start",
                             systemImage: "iphone.gen3.radiowaves.left.and.right", tone: .guide)
        }
    }

    private func coachingWith(badge: CaptureBadge, hint: CaptureHint) -> some View {
        VStack(spacing: Tokens.Spacing.s) {
            badge
            context.coaching(hint)
            Spacer()
        }
        .padding(Tokens.Spacing.l)
        .frame(maxWidth: .infinity)
    }

    /// No LiDAR: a card laid beside the part gives the scale. Its outline is projected onto the
    /// desk where it should go.
    private func noLiDAR(size: CGSize, view: CaptureViewpoint) -> some View {
        let card = [(70.0, -40.0), (155.6, -40.0), (155.6, 14.0), (70.0, 14.0)].map { view.point($0.0, $0.1, 0.5, in: size) }
        return ZStack {
            Path { path in path.addLines(card); path.closeSubpath() }
                .stroke(.white, style: StrokeStyle(lineWidth: 2, lineJoin: .round, dash: [6, 5]))
                .shadow(color: .black.opacity(0.5), radius: 1)
            Image(systemName: "creditcard")
                .font(.title3)
                .foregroundStyle(.white)
                .position(x: card.map(\.x).reduce(0, +) / 4, y: card.map(\.y).reduce(0, +) / 4)
            coachingWith(badge: CaptureBadge(Text(context.text("No LiDAR on this iPhone")), systemImage: "square.dashed", tone: .info),
                         hint: CaptureHint(id: "card", text: "Lay a card beside the part", long: "Lay a bank or ID card flat beside the part for scale",
                                           systemImage: "creditcard", tone: .guide))
        }
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private var unavailable: some View {
        switch context.variant {
        case "interrupted":
            ContentUnavailableView {
                Label(context.text("Camera in use"), systemImage: "video.badge.ellipsis")
            } description: {
                Text(context.text("Another app is using the camera. It comes back on its own.",
                                  long: "Another app or a call is using the camera. It comes back on its own when that ends."))
            }
        case "no-camera":
            ContentUnavailableView {
                Label(context.text("No camera here"), systemImage: "camera.badge.ellipsis")
            } description: {
                Text(context.text("Import photos or a model, or type the sizes.",
                                  long: "This device has no camera Thingforge can use. Import photos or a model, or type the sizes you know."))
            } actions: {
                Button(context.text("Import Photos"), systemImage: "photo.on.rectangle") {}
                    .buttonStyle(.glassProminent)
                Button(context.text("Type Sizes"), systemImage: "keyboard") {}
                    .buttonStyle(.glass)
            }
        default:
            ContentUnavailableView {
                Label(context.text("Camera is off"), systemImage: "video.slash.fill")
            } description: {
                Text(context.text("Thingforge uses the camera only while you measure or scan. Photos stay on this iPhone.",
                                  long: "Thingforge uses the camera only while you measure or scan, and the photos and depth stay on this iPhone unless you share them."))
            } actions: {
                Button(context.text("Open Settings")) {}
                    .buttonStyle(.glassProminent)
                Button(context.text("Import Instead"), systemImage: "photo.on.rectangle") {}
                    .buttonStyle(.glass)
            }
        }
    }
}

// MARK: - Permission primer

private struct PermissionPrimerStage: View {
    let context: EntryContext
    @State private var step = Step.primer

    enum Step { case primer, asking, camera, notNow }

    private var scan: Bool { context.variant == "scan" }

    var body: some View {
        Group {
            switch context.state == .error ? .notNow : step {
            case .primer:
                WhatsNewSheet(
                    title: Text(context.text(scan ? "Scan with the camera" : "Measure with the camera",
                                             long: scan ? "Scan an object with the camera" : "Measure a part with the camera")),
                    subtitle: Text(context.text("Thingforge needs the camera for this.",
                                                long: "Thingforge needs the camera for this. iOS asks next.")),
                    hero: WhatsNewSheet.Hero(systemImages: scan ? ["view.3d", "camera.viewfinder", "cube"] : ["camera.viewfinder", "ruler", "cube"],
                                             color: .gray),
                    features: features,
                    note: WhatsNewSheet.Note(Text(context.text("Photos and depth stay on this iPhone unless you share them. Nothing the camera sees is uploaded.",
                                                               long: "Photos and depth stay on this iPhone unless you share them. Thingforge never uploads what the camera sees, and no account is needed.")),
                                             systemImage: "hand.raised.fill"),
                    openTitle: Text(context.text("Open")),
                    continueTitle: Text(context.text("Continue")),
                    secondary: FlowAction(Text(context.text("Not Now"))) { step = .notNow }
                ) {
                    step = .asking
                }
            case .asking:
                VStack(spacing: Tokens.Spacing.l) {
                    CameraPlaceholder(title: Text(context.text("iOS asks here")),
                                      detail: Text(context.text("The system's own camera alert appears now; Thingforge never draws it.",
                                                                long: "The system's own camera alert appears now, with the words from the app's usage description. Thingforge never draws it.")))
                    Button(context.text("Allowed")) { step = .camera }
                        .buttonStyle(.glassProminent)
                        .controlSize(.large)
                    Button(context.text("Not Allowed")) { step = .notNow }
                        .buttonStyle(.glass)
                }
                .padding(.bottom, Tokens.Spacing.xl)
            case .camera:
                CaptureFeed(overlay: scan ? .mesh(.quiet) : .none, viewpoint: nil)
                    .ignoresSafeArea()
                    .overlay(alignment: .top) {
                        context.coaching(scan ? .named("walk") : .named("point")).padding(.top, Tokens.Spacing.xxl)
                    }
                    .overlay(alignment: .bottom) {
                        CaptureShutter(Text(context.text("Take Photo"))) {}.padding(.bottom, Tokens.Spacing.xxl)
                    }
                    .transition(.opacity)
            case .notNow:
                ContentUnavailableView {
                    Label(context.text("Camera is off"), systemImage: "video.slash.fill")
                } description: {
                    Text(context.text("You can import photos or a model, or type the sizes. Turn the camera on in Settings anytime.",
                                      long: "Everything else in Create works without the camera: import photos or a model, or type the sizes. Turn the camera on in Settings anytime."))
                } actions: {
                    Button(context.text("Import Photos"), systemImage: "photo.on.rectangle") {}
                        .buttonStyle(.glassProminent)
                    Button(context.text("Ask Again")) { step = .primer }
                        .buttonStyle(.glass)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .captureSurface()
        .animation(.default, value: step)
        .onChange(of: context.variant) { step = .primer }
    }

    private var features: [WhatsNewSheet.Feature] {
        scan
            ? [WhatsNewSheet.Feature(id: "walk", title: Text(context.text("Walk around the object")),
                                     detail: Text(context.text("About 40 photos make a model you can print.",
                                                               long: "About 40 photos from every side make a model you can print.")),
                                     systemImage: "figure.walk.motion", color: .teal),
               WhatsNewSheet.Feature(id: "depth", title: Text(context.text("Depth for true size")),
                                     detail: Text(context.text("LiDAR keeps the model to scale.", long: "On iPhones with LiDAR, depth keeps the model to its real size.")),
                                     systemImage: "dot.radiowaves.forward", color: .indigo),
               WhatsNewSheet.Feature(id: "device", title: Text(context.text("Built on this iPhone")),
                                     detail: Text(context.text("The model is made here, not on a server.")),
                                     systemImage: "iphone", color: .gray)]
            : [WhatsNewSheet.Feature(id: "measure", title: Text(context.text("Measure a part")),
                                     detail: Text(context.text("Lengths from the camera and LiDAR, with their tolerance.",
                                                               long: "Widths, heights and holes from the camera and LiDAR, each with its tolerance.")),
                                     systemImage: "ruler", color: .orange),
               WhatsNewSheet.Feature(id: "photo", title: Text(context.text("Keep a photo")),
                                     detail: Text(context.text("The part's photo is saved with its project.")),
                                     systemImage: "photo", color: .blue),
               WhatsNewSheet.Feature(id: "fit", title: Text(context.text("Check a fit")),
                                     detail: Text(context.text("See a print beside the real part.", long: "See a print at full size beside the real part, later.")),
                                     systemImage: "arkit", color: .purple)]
    }
}

// MARK: - Capture screen

private struct CaptureScreenStage: View {
    let context: EntryContext
    @State private var mode = "part"
    @State private var zoom = 1.0
    @State private var open = false
    @State private var torch = false
    @State private var grid = false
    @State private var mesh = true
    @State private var scanning = false
    @State private var photos = 0
    @State private var selected: String? = "Width"
    @Environment(\.forgeMotion) private var motion

    private var scan: Bool { mode == "scan" }

    var body: some View {
        let measuring = context.variant == "measuring"
        CaptureStage(context: context, overlay: scan && mesh ? .mesh(.quiet) : .none, base: CaptureViewpoint(zoom: zoom),
                     orbits: scan && scanning, coverage: min(1, 0.3 + Double(photos) / 40), height: 700, width: 360) { size, view in
            overlays(size: size, view: view, measuring: measuring)
            VStack(spacing: Tokens.Spacing.s) {
                topBar
                if !measuring {
                    context.coaching(scan ? (photos >= 40 ? .named("done") : .named("walk")) : .named("point"))
                        .id(scan)
                        .transition(motion.reduced ? AnyTransition.opacity : AnyTransition(.blurReplace))
                }
                Spacer()
                if measuring {
                    Button(context.text("Use These Sizes"), systemImage: "checkmark") {}
                        .buttonStyle(.glassProminent)
                        .controlSize(.large)
                } else if !scan {
                    ZoomDial(zoom: $zoom)
                }
                modeSwitch
                CaptureToolTray(leading: [CaptureTool(id: "import", title: Text(context.text("Import")), systemImage: "photo.on.rectangle") {},
                                          CaptureTool(id: "measure", title: Text(context.text("Measure")), systemImage: "ruler", isSelected: measuring) {}],
                                trailing: []) {
                    if scan {
                        CaptureShutter(Text(context.text("Scan")), isRunning: $scanning, progress: Double(photos) / 40,
                                       isBusy: context.state == .loading)
                    } else {
                        CaptureShutter(Text(context.text("Take Photo")), isBusy: context.state == .loading) { photos += 1 }
                    }
                } extra: {
                    LastCaptureButton(Text(context.text("Photos")), count: photos) {} thumbnail: { CaptureThumbnail() }
                }
            }
            .padding(Tokens.Spacing.m)
            .paced(value: mode)
        }
        .swipesBetweenModes(["part", "scan"], selection: $mode)
        .disabled(context.state == .disabled)
        .onAppear { mode = context.variant == "scan" ? "scan" : "part" }
        .onChange(of: context.variant) { mode = context.variant == "scan" ? "scan" : "part"; photos = 0; scanning = false }
        .task(id: scanning) {
            while scanning, photos < 40, !Task.isCancelled {
                try? await Task.sleep(for: .seconds(max(0.15, motion.duration(0.45))))
                if scanning { photos += 1 }
            }
            scanning = false
        }
    }

    @ViewBuilder private func overlays(size: CGSize, view: CaptureViewpoint, measuring: Bool) -> some View {
        if grid {
            Path { path in
                for i in 1...2 {
                    let x = size.width * Double(i) / 3, y = size.height * Double(i) / 3
                    path.move(to: CGPoint(x: x, y: 0)); path.addLine(to: CGPoint(x: x, y: size.height))
                    path.move(to: CGPoint(x: 0, y: y)); path.addLine(to: CGPoint(x: size.width, y: y))
                }
            }
            .stroke(.white.opacity(0.35), lineWidth: 0.75)
            .allowsHitTesting(false)
        }
        if measuring {
            ForEach([("Width", 0, 1, 84.0, 1.0), ("Height", 3, 7, 35, -1), ("Depth", 5, 6, 42, 1)], id: \.0) { reading in
                MeasurementCallout(from: view.corner(reading.1, in: size), to: view.corner(reading.2, in: size),
                                   value: Text(context.captureLength(reading.3)), detail: Text(context.captureTolerance(2)),
                                   isSelected: selected == reading.0, labelSide: reading.4)
                    .accessibilityAction(named: Text(context.text("Select"))) { selected = reading.0 }
            }
        } else if scan {
            let base = view.point(0, 0, 0, in: size)
            let sides = (0..<8).map { min(max(Double(photos) / 40 * 8 - Double($0), 0), 1) }
            CoverageRing(sides: sides, top: Double(photos) / 40, heading: (view.yaw + 360).truncatingRemainder(dividingBy: 360), tilted: true)
                .frame(width: view.subjectFrame(in: size, padding: 0).width * 1.9)
                .position(x: base.x, y: base.y - Tokens.Spacing.s)
                .allowsHitTesting(false)
        } else {
            let frame = view.subjectFrame(in: size)
            GuideFrame(phase: .locked, label: Text(context.text("Storage bin")))
                .frame(width: frame.width, height: frame.height)
                .position(x: frame.midX, y: frame.midY)
                .allowsHitTesting(false)
        }
    }

    private var topBar: some View {
        ZStack(alignment: .top) {
            CaptureTopBar {
                VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                    CaptureBadge(Text(context.captureTolerance(2)), systemImage: "dot.radiowaves.forward")
                    if zoom < 0.95 {
                        CaptureBadge(Text(context.text("Macro")), systemImage: "camera.macro", tone: .on)
                    }
                }
            } controls: {
                if context.choice("menus") == "More" {
                    GlassEffectContainer(spacing: Tokens.Spacing.s) {
                        HStack(spacing: Tokens.Spacing.s) {
                            Toggle(isOn: $torch) { Label(context.text("Torch"), systemImage: torch ? "flashlight.on.fill" : "flashlight.off.fill") }
                                .toggleStyle(.hud)
                            CaptureMoreMenu(Text(context.text("More"))) {
                                Toggle(context.text("Grid"), systemImage: "squareshape.split.3x3", isOn: $grid)
                                Toggle(context.text("Mesh"), systemImage: "cube.transparent", isOn: $mesh)
                            }
                        }
                    }
                }
            }
            if context.choice("menus") == "Disclosure" {
                CaptureDisclosure(Text(context.text("Controls")), isExpanded: $open) {
                    Toggle(isOn: $torch) { Label(context.text("Torch"), systemImage: torch ? "flashlight.on.fill" : "flashlight.off.fill") }
                    Toggle(isOn: $grid) { Label(context.text("Grid"), systemImage: "squareshape.split.3x3") }
                    Toggle(isOn: $mesh) { Label(context.text("Mesh"), systemImage: "cube.transparent") }
                }
            }
        }
    }

    @ViewBuilder private var modeSwitch: some View {
        let modes = [CanvasMode("part", title: Text(context.text("Part")), systemImage: "cube"),
                     CanvasMode("scan", title: Text(context.text("Scan")), systemImage: "view.3d")]
        if context.choice("switch") == "Strip" {
            CaptureModeStrip(Text(context.text("Mode")), modes: modes, selection: $mode)
        } else {
            FloatingModeSwitch(Text(context.text("Mode")), modes: modes, selection: $mode)
        }
    }
}
