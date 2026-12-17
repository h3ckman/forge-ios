// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension CreateAndSystemScenes {
    static let capture = GalleryEntry(
        id: "scene.capture", name: "Capture",
        summary: "Scanning a part: the camera's picture, the scrims, one instruction at a time, and the coverage dial filling up.",
        group: .mediaAndCapture, layer: .scene, status: .needsReview,
        rules: [48, 33, 3, 7, 30, 32, 39, 42, 43],
        builtFrom: ["Capture Screen", "Overlays on Media", "CaptureFeed", "MediaScrim", "CoachingCapsule", "CoverageRing",
                    "GuideFrame", "CaptureBadge", "CaptureMoreMenu", ".toggleStyle(.glass)", "FloatingModeSwitch", "CaptureToolTray",
                    "CaptureShutter", "LastCaptureButton", "CaptureTopBar", "CaptureGrid", ".captureSurface()", "TimelineView",
                    "Button(role: .close)", ".fullScreenCover(item:)"],
        usedIn: ["Create: scanning and measuring a part"],
        whenToUse: "To watch a scan go from start to finish: the frame finds the bin and locks, the scan starts, the phone walks around it while the dial fills side by side, the coaching changes as it goes, and the last side finishes it. It opens from Create as a full-screen cover and closes with its X (rule 7).",
        whenNotToUse: "Not Object Capture's own screen, which draws its dial inside `ObjectCaptureView` and is used as it is. The feed is our drawn desk, never a real camera.",
        motion: "The phone drifts in the hand and walks around the bin while scanning; the dial's ticks light as each side is covered; a new instruction replaces the last with a blur. With Reduce Motion the view steps around the bin a photo at a time and instructions swap in place.",
        snippet: """
        ZStack {
            CaptureFeed(overlay: .mesh(.quiet), viewpoint: view, coverage: coverage)
            CoverageRing(sides: sides, top: top, heading: view.yaw, tilted: true)   // on the bin
            MediaScrim(.top); MediaScrim(.bottom)                                   // the camera's treatment
            VStack { badges; CoachingCapsule(Text("Walk slowly around it"), …); Spacer(); modeSwitch; tray }
        }
        .captureSurface()
        """,
        stage: .screen, backdrop: .plain, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        CaptureScanScene(context: context)
    }
}

/// A photo-series scan of the storage bin, from finding it to the last side. It runs as a
/// full-screen cover (rule 7), and its X dismisses the cover.
struct CaptureScanScene: View {
    let context: EntryContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.isGallerySnapshot) private var isSnapshot
    @Environment(\.isGalleryThumbnail) private var isThumbnail
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.forgeMotion) private var motion
    @State private var mode = "scan"
    @State private var aim = GuideFrame.Phase.searching
    @State private var scanning = false
    @State private var photos = 0
    @State private var torch = false
    @State private var grid = false
    @State private var mesh = true

    private static let photosNeeded = 40

    /// Cards and snapshots show the scan two thirds of the way round, held still.
    private var holdsStill: Bool { isSnapshot || isThumbnail }
    private var shownPhotos: Int { holdsStill ? 26 : photos }
    private var scan: Bool { mode == "scan" }
    private var done: Bool { shownPhotos >= Self.photosNeeded }
    private var started: Bool { shownPhotos > 0 }
    private var drifts: Bool { !holdsStill && !motion.reduced && motion.speed > 0 }

    var body: some View {
        GeometryReader { proxy in
            Group {
                if drifts {
                    TimelineView(.animation(minimumInterval: 1.0 / 30)) { timeline in
                        let time = timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 10_000)
                        picture(size: proxy.size, view: scanning ? .orbit(time, period: 18) : .handheld(time))
                    }
                } else {
                    // Still, the view steps around the bin a photo at a time.
                    picture(size: proxy.size, view: CaptureViewpoint(yaw: CaptureViewpoint.standard.yaw + Double(shownPhotos) * 9))
                }
            }
        }
        .ignoresSafeArea()
        .overlay { scrims }
        .overlay { controls }
        .captureSurface()
        .swipesBetweenModes(["part", "scan"], selection: $mode)
        .task { await findThePart() }
        .task(id: scanning) { await takePhotos() }
        .onChange(of: mode) { restart() }
        .accessibilityIdentifier(context.id("capture"))
    }

    // MARK: The picture and what's projected on it

    private var coverage: Double { Double(shownPhotos) / Double(Self.photosNeeded) }

    private func picture(size: CGSize, view: CaptureViewpoint) -> some View {
        CaptureFeed(condition: hint.condition, overlay: scan && mesh && started ? .mesh(.quiet) : .none, viewpoint: view,
                    coverage: min(1, 0.3 + coverage))
            .overlay { projected(size: size, view: view) }
    }

    @ViewBuilder private func projected(size: CGSize, view: CaptureViewpoint) -> some View {
        if grid {
            CaptureGrid()
        }
        if scan, started {
            let base = view.point(0, 0, 0, in: size)
            let sides = (0..<8).map { min(max(coverage * 8 - Double($0), 0), 1) }
            CoverageRing(sides: sides, top: coverage, heading: (view.yaw + 360).truncatingRemainder(dividingBy: 360), tilted: true)
                .frame(width: view.subjectFrame(in: size, padding: 0).width * 1.9)
                .position(x: base.x, y: base.y - Tokens.Spacing.s)
                .allowsHitTesting(false)
        } else {
            let frame = view.subjectFrame(in: size)
            GuideFrame(phase: scan ? aim : .locked, label: Text(context.text("Storage bin")))
                .frame(width: frame.width, height: frame.height)
                .position(x: frame.midX, y: frame.midY)
                .allowsHitTesting(false)
        }
    }

    /// The camera's treatment from the overlay study: the top and bottom edges darkened under
    /// white words and the glass controls.
    private var scrims: some View {
        GeometryReader { proxy in
            VStack(spacing: 0) {
                MediaScrim(.top).frame(height: proxy.size.height / 4)
                Spacer(minLength: 0)
                MediaScrim(.bottom).frame(height: proxy.size.height / 3)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    // MARK: The control layer

    private var hint: CaptureHint {
        if !scan { return .named("point") }
        if done { return .named("done") }
        if !started { return aim == .locked ? .named("walk") : .named("point") }
        // Partway round, the phone outpaces the camera for a moment.
        if (14...17).contains(shownPhotos), !holdsStill { return .named("slow") }
        return .named("walk")
    }

    private var controls: some View {
        VStack(spacing: Tokens.Spacing.s) {
            topBar
            context.coaching(hint)
                .id(hint.id)
                .transition(motion.transition(AnyTransition(.blurReplace)))
            Spacer(minLength: 0)
            if done, scan {
                Button(context.text("Finish Scan"), systemImage: "checkmark") { restart() }
                    .buttonStyle(.glassProminent)
                    .controlSize(.large)
                    .accessibilityIdentifier(context.id("finish"))
            }
            if sizeClass != .regular {
                modeSwitch
                tray(axis: .horizontal)
            }
        }
        .overlay(alignment: .trailing) {
            if sizeClass == .regular {
                VStack(spacing: Tokens.Spacing.l) {
                    tray(axis: .vertical)
                        .fixedSize(horizontal: false, vertical: true)
                    lastCapture
                    modeSwitch
                }
            }
        }
        .padding(Tokens.Spacing.m)
        .paced(value: hint.id)
        .paced(value: mode)
        .paced(value: done)
    }

    private var topBar: some View {
        CaptureTopBar {
            HStack(alignment: .top, spacing: Tokens.Spacing.s) {
                Button(role: .close) { dismiss() }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .controlSize(.large)
                    .accessibilityIdentifier(context.id("close"))
                VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                    CaptureBadge(Text(context.captureTolerance(2)), systemImage: "dot.radiowaves.forward")
                    if hint.id == "slow" {
                        CaptureBadge(Text(context.text("Moving fast")), systemImage: "hare.fill", tone: .caution)
                    }
                }
            }
        } controls: {
            GlassEffectContainer(spacing: Tokens.Spacing.s) {
                HStack(spacing: Tokens.Spacing.s) {
                    Toggle(isOn: $torch) { Label(context.text("Torch"), systemImage: torch ? "flashlight.on.fill" : "flashlight.off.fill") }
                        .toggleStyle(.glass)
                    CaptureMoreMenu(Text(context.text("More"))) {
                        Toggle(context.text("Grid"), systemImage: "squareshape.split.3x3", isOn: $grid)
                        Toggle(context.text("Mesh"), systemImage: "cube.transparent", isOn: $mesh)
                    }
                }
            }
        }
    }

    private var modeSwitch: some View {
        FloatingModeSwitch(Text(context.text("Mode")), selection: $mode) {
            Label(context.text("Part"), systemImage: "cube").tag("part")
            Label(context.text("Scan"), systemImage: "view.3d").tag("scan")
        }
    }

    /// The shutter alone in the middle, the photos at the trailing end (below it in a column).
    private func tray(axis: Axis) -> some View {
        CaptureToolTray(axis: axis) {
            if scan {
                CaptureShutter(Text(context.text(done ? "Scan Again" : "Scan")), isRunning: $scanning, progress: coverage)
                    .accessibilityIdentifier(context.id("shutter"))
            } else {
                CaptureShutter(Text(context.text("Take Photo"))) { photos += 1 }
                    .accessibilityIdentifier(context.id("shutter"))
            }
        }
        .overlay(alignment: .trailing) {
            if axis == .horizontal { lastCapture }
        }
    }

    private var lastCapture: some View {
        LastCaptureButton(Text(context.text("Photos")), count: shownPhotos) {} thumbnail: {
            CaptureThumbnail(yaw: CaptureViewpoint.standard.yaw + Double(shownPhotos) * 9)
        }
        // A picture-sized control: its count stays the thumbnail's size, and a long press shows
        // it large (UI-44, SWIFTUI-84).
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .accessibilityShowsLargeContentViewer()
    }

    // MARK: Running the scan

    /// The frame looks for the bin, settles on it and locks, then the scan starts by itself once,
    /// so the dial fills without a tap. The shutter stops and starts it from then on.
    private func findThePart() async {
        guard !holdsStill else { return }
        for phase in [GuideFrame.Phase.aligned, .locked] {
            try? await Task.sleep(for: .seconds(max(0.3, motion.duration(1.2))))
            guard !Task.isCancelled else { return }
            withAnimation(motion.resolve(.forge(duration: Tokens.Motion.Duration.slow))) { aim = phase }
        }
        try? await Task.sleep(for: .seconds(max(0.3, motion.duration(1))))
        if !Task.isCancelled, scan, photos == 0 { scanning = true }
    }

    private func takePhotos() async {
        guard scanning else { return }
        if photos >= Self.photosNeeded { photos = 0 }
        while scanning, photos < Self.photosNeeded, !Task.isCancelled {
            try? await Task.sleep(for: .seconds(max(0.15, motion.duration(0.45))))
            if scanning { photos += 1 }
        }
        scanning = false
    }

    private func restart() {
        scanning = false
        photos = 0
        aim = .locked
    }
}
