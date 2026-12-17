// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension GlassMediaPatternEntries {
    static let overlayStudy = GalleryEntry(
        id: "kit.overlay-study", name: "Overlay Study",
        summary: "Six ways to put words and marks over a picture, and the one chosen for the camera, the plate and photos.",
        group: .glassAndOverlays, layer: .pattern, status: .needsReview,
        variants: [Variant("recommended", "Recommended", note: "The full grid, every treatment over every backdrop in each condition, is Foundations › Glass › Overlay Study.")]
            + OverlayTreatment.allCases.map { Variant($0.rawValue, $0.name) },
        states: [.full],
        controls: [.choice("backdrop", "Backdrop", StudyBackdrop.names, initial: StudyBackdrop.camera.rawValue),
                   .toggle("paused", "Paused print")],
        rules: [33, 41, 42, 44, 45],
        builtFrom: ["PrintStatusOverlay", "OverlayTreatment", "OverlayMedia.recommended", "MediaScrim", "OverlayPanel",
                    "OverlayCapsule", "LiveMark", "Reticle", ".glassEffect(.regular, in:)", ".regularMaterial", ".ultraThinMaterial",
                    "UIHostingController.traitOverrides"],
        usedIn: ["The live camera", "The plate", "Model pages and Discover", "Capture"],
        whenToUse: "Pick by the picture. The camera: top and bottom scrims, white words, the middle left clear; the camera is always dark and its light sits at the top edge where the scrim is darkest, and a gradient doesn't change with Reduce Transparency. The plate: glass controls, since everything over our own quiet canvas is the control layer and iOS handles Reduce Transparency and Increase Contrast for glass. Photos: a compact material panel, which reads over bright, busy pictures in Light and Dark, where white words on a scrim can't reach 4.5:1 over a bright sky. Everywhere: states in solid capsules, marks outlined, controls glass.",
        whenNotToUse: "Glass on content, or a treatment chosen per screen: one per kind of picture keeps the app consistent. Never color alone for a state (the Live capsule says Live). Words with only an outline are for marks, not readings.",
        motion: "Readings roll in place and the Live mark's dot pulses while motion is allowed. With Reduce Motion the values change at once and the dot holds still. Judge it with Tune's Appearance and Contrast, and with Reduce Transparency on the device.",
        snippet: """
        cameraPicture
            .overlay(alignment: .top) {
                PrintStatusOverlay(readout, treatment: OverlayMedia.camera.recommended)
            }
        """,
        stage: .inline(minHeight: 460), backdrop: .grouped,
        added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        OverlayStudyStage(context: context)
    }

    static let mediaHUD = GalleryEntry(
        id: "kit.media-hud", name: "Media HUD",
        summary: "The hands-on layer over a camera: HUD toggles, a zoom dial, focus and exposure, a timeline scrubber.",
        group: .mediaAndCapture, layer: .pattern, status: .needsReview,
        variants: [Variant("hud", "HUD Toggles"),
                   Variant("zoom", "Zoom Dial", note: "Tap a stop, or drag across the stops and they become a dial for any zoom between."),
                   Variant("focus", "Focus and Exposure", note: "Tap to focus; drag up or down anywhere to brighten or darken."),
                   Variant("timeline", "Timeline Scrubber", note: "Drag along the strip to look back; Live jumps to now."),
                   Variant("all", "Everything")],
        states: [.full, .disabled],
        controls: [.choice("light", "Camera light", ["Warm", "Cool", "Night vision"]),
                   .toggle("grid", "Grid", false), .toggle("flash", "Light on", false)],
        rules: [33, 36, 39, 42, 43, 45],
        builtFrom: ["Toggle", "GlassToggleStyle", ".toggleStyle(.glass)",
                    "ZoomDial", "FocusExposureOverlay", ".exposureAdjusted(_:)", "ThumbnailScrubber", "Reticle",
                    ".accessibilityAdjustableAction", ".accessibilityActions", ".sensoryFeedback", ".contentTransition(.symbolEffect(.replace))"],
        usedIn: ["The live camera", "Capture", "Time-lapse playback (later)"],
        whenToUse: "Controls you use while looking at a camera: switches that are on or off (the enclosure light, a grid, units) as iOS's glass toggle, selected while on; zoom as stops that become a dial when you drag; focus and exposure where you touch; a timeline under the picture to look back. Every gesture has a button or VoiceOver action that does the same.",
        whenNotToUse: "Settings that aren't about the picture in front of you (those go in a sheet), or more than four switches in a row (put the rest in a menu). Camera surfaces are always dark, with the accent only on what's selected.",
        motion: "Switches show their state in iOS's glass; the dial grows out of the stops and folds back a moment after you let go, with a tick as it turns and a click at each stop; the focus square shrinks onto the point and dims; the scrubber's preview grows from the strip. With Reduce Motion they all change at once, and the haptics still play.",
        snippet: """
        Toggle(isOn: $light) { Label("Light", systemImage: "lightbulb") }
            .toggleStyle(.glass)
        ZoomDial(zoom: $zoom, stops: [0.5, 1, 2])
        picture.overlay { FocusExposureOverlay(focus: $focus, exposure: $exposure) }
        """,
        stage: .inline(minHeight: 500), backdrop: .darkPhoto,
        added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        MediaHUDStage(context: context)
    }
}

// MARK: - Overlay study

private struct OverlayStudyStage: View {
    let context: EntryContext
    @Environment(\.isGallerySnapshot) private var isSnapshot
    @Environment(\.isGalleryThumbnail) private var isThumbnail

    private var backdrop: StudyBackdrop { StudyBackdrop(rawValue: context.choice("backdrop")) ?? .camera }
    private var readout: PrintReadout { context.glassMediaReadout(paused: context.flag("paused")) }

    /// The stage is pushed content: the Gallery's stacks don't know this page.
    private enum Route: Hashable { case fullStudy }

    var body: some View {
        VStack(spacing: Tokens.Spacing.l) {
            if let treatment = OverlayTreatment(rawValue: context.variant) {
                OverlayStudyCell(treatment: treatment, backdrop: backdrop, readout: readout)
                    .frame(maxWidth: 560)
                    .aspectRatio(4 / 3, contentMode: .fit)
                Text(treatment.studyNote)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .studyCaptionGround()
                    .frame(maxWidth: 560, alignment: .leading)
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: Tokens.Spacing.m) { recommended }
                    VStack(spacing: Tokens.Spacing.l) { recommended }
                }
            }
            if !isSnapshot, !isThumbnail {
                NavigationLink(value: Route.fullStudy) {
                    Label("Open the Full Study", systemImage: "square.grid.3x3")
                }
                .buttonStyle(.bordered)
            }
        }
        .navigationDestination(for: Route.self) { _ in OverlayStudyPage() }
        .accessibilityIdentifier(context.id("study"))
    }

    @ViewBuilder private var recommended: some View {
        ForEach(OverlayMedia.allCases) { media in
            VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                OverlayStudyCell(treatment: media.recommended, backdrop: media.studyBackdrop, readout: readout)
                    .environment(\.colorScheme, media == .camera ? .dark : colorScheme)
                    .overlayStudyCellFrame()
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                    Label { Text(media.name) } icon: { Image(systemName: media.systemImage) }
                        .font(.headline)
                    Text(media.recommended.name).font(.subheadline).foregroundStyle(.secondary)
                }
                .studyCaptionGround()
            }
            .accessibilityElement(children: .combine)
        }
    }

    @Environment(\.colorScheme) private var colorScheme
}

private extension View {
    /// Words under a cell sit on a material, so they read over every backdrop the stage shows
    /// (rule 33).
    func studyCaptionGround() -> some View {
        padding(.horizontal, Tokens.Spacing.s)
            .padding(.vertical, Tokens.Spacing.xs)
            .background(.regularMaterial, in: .rect(cornerRadius: Tokens.Radius.m))
    }
}

// MARK: - Media HUD

private struct MediaHUDStage: View {
    let context: EntryContext
    @State private var light: Bool
    @State private var grid: Bool
    @State private var level = false
    @State private var inches = false
    @State private var zoom = 1.0
    @State private var focus: UnitPoint?
    @State private var exposure = 0.0
    @State private var position = 1.0
    @Environment(\.isGallerySnapshot) private var isSnapshot

    init(context: EntryContext) {
        self.context = context
        _light = State(initialValue: context.flag("flash"))
        _grid = State(initialValue: context.flag("grid"))
    }

    private var lighting: PrintFeed.Lighting {
        switch context.choice("light") {
        case "Cool": .cool
        case "Night vision": .infrared
        default: .warm
        }
    }

    private var shows: (hud: Bool, zoom: Bool, focus: Bool, timeline: Bool) {
        switch context.variant {
        case "zoom": (false, true, false, false)
        case "focus": (false, false, true, false)
        case "timeline": (false, false, false, true)
        case "all": (true, true, true, false)
        default: (true, false, false, false)
        }
    }

    /// The timeline's frames: a still every few minutes of the print so far.
    private static let frames = 12

    var body: some View {
        picture
            .overlay { if grid { thirds } }
            .overlay { if level { levelLine } }
            .overlay { if shows.focus { FocusExposureOverlay(focus: $focus, exposure: $exposure) } }
            .overlay(alignment: .top) { if shows.hud { hud.padding(Tokens.Spacing.m) } }
            .overlay(alignment: .bottom) {
                VStack(spacing: Tokens.Spacing.m) {
                    if inches && shows.hud {
                        OverlayCapsule(Text("\(context.text("Width")) \(context.length(40))"), systemImage: "ruler")
                    }
                    if shows.zoom { ZoomDial(zoom: $zoom) }
                    if shows.timeline { timeline }
                }
                .padding(Tokens.Spacing.m)
                .background(alignment: .bottom) { MediaScrim(.bottom).padding(.top, -Tokens.Spacing.xl) }
            }
            .canvasWindow(height: 460)
            .environment(\.colorScheme, .dark)
            .disabled(context.state == .disabled)
            .onChange(of: context.flag("grid")) { _, on in grid = on }
            .onChange(of: context.flag("flash")) { _, on in light = on }
            .accessibilityIdentifier(context.id("hud"))
    }

    /// The picture as the controls change it: zoomed, brighter with the light on, and earlier
    /// on the timeline.
    @ViewBuilder private var picture: some View {
        let atLive = position > 0.995
        Group {
            if shows.timeline && !atLive {
                PrintFeed(subject: .tower, lighting: lighting, moment: position * 80, label: "CAM 1")
            } else {
                SampleFeed(subject: .tower, lighting: lighting, label: "CAM 1")
            }
        }
        .exposureAdjusted(exposure + (light ? 0.9 : 0))
        .scaleEffect(pow(max(zoom, 0.5) / 0.5, 0.6), anchor: .center)
        .clipped()
    }

    private var hud: some View {
        GlassEffectContainer(spacing: Tokens.Spacing.s) {
            HStack(spacing: Tokens.Spacing.s) {
                Toggle(isOn: $light) { Label("Light", systemImage: "lightbulb") }
                Toggle(isOn: $grid) { Label("Grid", systemImage: "squareshape.split.3x3") }
                Toggle(isOn: $level) { Label("Level", systemImage: "level") }
                Toggle(isOn: $inches) { Label("Inches", systemImage: "ruler") }
            }
            .toggleStyle(.glass)
        }
    }

    /// The thirds, as Camera's grid draws them: thin lines with a dark halo.
    private var thirds: some View {
        Canvas { context, size in
            var path = Path()
            for f in [1.0 / 3, 2.0 / 3] {
                path.move(to: CGPoint(x: size.width * f, y: 0))
                path.addLine(to: CGPoint(x: size.width * f, y: size.height))
                path.move(to: CGPoint(x: 0, y: size.height * f))
                path.addLine(to: CGPoint(x: size.width, y: size.height * f))
            }
            context.stroke(path, with: .color(.black.opacity(0.35)), lineWidth: 2)
            context.stroke(path, with: .color(.white.opacity(0.7)), lineWidth: 0.75)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// The level: a line across the middle, broken where it's level.
    private var levelLine: some View {
        HStack(spacing: Tokens.Spacing.xl) {
            Capsule().frame(width: Tokens.Spacing.xxxl, height: 2)
            Capsule().frame(width: Tokens.Spacing.xxxl, height: 2)
        }
        .foregroundStyle(.white)
        .shadow(color: .black.opacity(0.6), radius: 1)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var timeline: some View {
        ThumbnailScrubber(position: $position, count: Self.frames, isLive: true, time: { position in
            if position > 0.995 { return Text("Live") }
            let minutes = Int((1 - position) * 48)
            return Text(Duration.seconds(minutes * 60), format: .units(allowed: [.hours, .minutes], width: .abbreviated))
        }) { frame in
            PrintFeed(subject: .tower, lighting: lighting, moment: Double(frame) / Double(Self.frames - 1) * 80, showsTimestamp: false)
        }
    }
}
