// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

// The overlays on a capture feed: what the camera screen draws on the picture
// (`docs/plans/gallery-capture.md` §2, "Overlays").

extension CaptureEntries {
    static let coaching = GalleryEntry(
        id: "kit.capture-coaching", name: "Coaching Capsule",
        summary: "One instruction at a time over the camera: the next step, in words.",
        group: .mediaAndCapture, layer: .component, status: .needsReview,
        variants: [Variant("sequence", "Sequence", note: "Steps through the hints every few seconds; the feed changes with each problem."),
                   Variant("guide", "Guide"), Variant("caution", "Caution"), Variant("done", "Done"),
                   Variant("every-tone", "Every Tone")],
        controls: [.textLength, .captureFeed, .toggle("distance", "Distance reading", true)],
        rules: [48, 33, 35, 39, 41, 42, 44, 45],
        builtFrom: ["CoachingCapsule", "Label", ".labelStyle(.coaching(_:))", "CapsuleLabelStyle", ".glassEffect(.regular, in: .capsule)", ".symbolEffect(.bounce, value:)",
                    ".transition(.blurReplace)", "MotionPolicy.transition(_:)", ".accessibilityAddTraits(.updatesFrequently)", "Tokens.Color.Status"],
        usedIn: ["Create › Part", "Create › Scan", "Measure"],
        whenToUse: "The one thing the person should do next, while the camera runs: point, move closer, slow down, more light. One at a time, centered near the top, in words with a symbol; a reading (how far to move) on a second line. Map ARKit's tracking reasons and Object Capture's feedback onto it.",
        whenNotToUse: "Not for errors that stop the camera (use a capture state), for settings, or for two hints at once. Never over Object Capture's own view, which coaches itself.",
        motion: "A new hint replaces the last with a blur and its symbol bounces once. With Reduce Motion the new hint fades in.",
        snippet: """
        CoachingCapsule(Text("Move closer"), detail: Text("About 30 cm away"),
                        systemImage: "arrow.down.forward.and.arrow.up.backward")
            .id(hint)
            .transition(motion.transition(AnyTransition(.blurReplace)))
        """,
        stage: .inline(minHeight: 480), backdrop: .plain, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        CoachingStage(context: context)
    }

    static let guideFrame = GalleryEntry(
        id: "kit.capture-guide-frame", name: "Guide Frame and Reticle",
        summary: "Where to aim: corner brackets that find the part and lock on, or a center mark.",
        group: .mediaAndCapture, layer: .component, status: .needsReview,
        variants: [Variant("finding", "Finding the Part", note: "Searching, then aligned on the bin, then locked, in a loop."),
                   Variant("frame", "Guide Frame"), Variant("crosshair", "Center Mark"), Variant("corners", "Full Frame")],
        controls: [.captureFeed, .choice("phase", "Phase", ["Searching", "Aligned", "Locked"], initial: "Aligned"), .captureDrift],
        rules: [48, 42, 39, 41, 45],
        builtFrom: ["GuideFrame", "Reticle", "Shape.animatableData", ".sensoryFeedback(.success, trigger:)",
                    ".symbolEffect(.drawOn)", ".glassEffect(.regular, in: .capsule)"],
        usedIn: ["Create › Part", "Create › Scan"],
        whenToUse: "Telling the person where the part should sit and when the camera has found it: brackets breathe while searching, settle on the part, and lock with the accent, a check and a tap of haptics. A center mark for aiming one point, such as a measurement's end.",
        whenNotToUse: "Not as decoration around the whole feed, and not over Object Capture's own box and reticle (hide those with `.hideObjectReticle` only if ours replaces them).",
        motion: "Searching, the brackets breathe; found, they move to the part; locked, they close in and the check draws on. With Reduce Motion they move at once and don't breathe.",
        snippet: """
        GuideFrame(phase: found ? .locked : .searching, label: Text("Bin found"))
            .frame(width: box.width, height: box.height)
            .position(x: box.midX, y: box.midY)
        """,
        stage: .inline(minHeight: 480), backdrop: .plain, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        GuideFrameStage(context: context)
    }

    static let coverageRing = GalleryEntry(
        id: "kit.capture-coverage-ring", name: "Coverage Ring",
        summary: "How much of the part the photos cover, around it on the desk.",
        group: .mediaAndCapture, layer: .component, status: .needsReview,
        variants: [Variant("walk", "Walking Around", note: "The phone walks around the bin and the ring fills behind it."),
                   Variant("desk", "On the Desk"), Variant("thin", "Thin Sides"), Variant("flat", "In the Corner"),
                   Variant("complete", "Complete")],
        states: [.full, .empty],
        controls: [.captureFeed, .count("sides", "Sides", 4...12, initial: 8), .count("covered", "Covered (%)", 0...100, initial: 62)],
        rules: [48, 42, 32, 39, 43],
        builtFrom: ["CoverageRing", "Gauge", "CoverageGaugeStyle", ".gaugeStyle(.accessoryCircularCapacity)", "Canvas", ".rotation3DEffect",
                    "Tokens.Color.Status.warning"],
        usedIn: ["Create › Scan (photo series)"],
        whenToUse: "A photo-series scan where we take the pictures: each side lights as it's photographed, thin sides are dashed and marked, the pointer shows where the phone is, and the top has its own gauge. VoiceOver reads the total and what's thin.",
        whenNotToUse: "Not with Object Capture's guided session, which draws its own dial (use Apple's view as it is). Not for a single photo.",
        motion: "Ticks light as photos land and the pointer follows the phone. With Reduce Motion they change at once.",
        snippet: """
        CoverageRing(sides: coverage.sides, top: coverage.top, heading: heading, tilted: true,
                     summary: Text("Thin on the back"))
            .frame(width: ringSize)
            .position(baseCenter)
        """,
        stage: .inline(minHeight: 480), backdrop: .plain, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        CoverageRingStage(context: context)
    }

    static let measurement = GalleryEntry(
        id: "kit.capture-measurement", name: "Measurement Callouts",
        summary: "Lengths drawn on the picture between two points, with their reading and tolerance.",
        group: .mediaAndCapture, layer: .component, status: .needsReview,
        variants: [Variant("box", "Width, Depth, Height"), Variant("single", "One Reading"),
                   Variant("rough", "Rough", note: "Without LiDAR, from the desk's plane: dashed and wider tolerance."),
                   Variant("selected", "Selected")],
        controls: [.captureFeed, .choice("selected", "Selected", ["None", "Width", "Depth", "Height"], initial: "None"), .captureDrift],
        rules: [48, 42, 35, 41, 43, 45],
        builtFrom: ["MeasurementCallout", "Path", ".glassEffect(.regular, in: .capsule)", ".monospacedDigit()",
                    "CaptureScene.project(_:from:in:)"],
        usedIn: ["Create › Part", "Measure"],
        whenToUse: "A measured length on the part: the line between its ends, the reading beside its middle, and the source and tolerance in words. Rough readings (a plane, no LiDAR) are dashed. The one being edited or read takes the accent; tap a reading to select it.",
        whenNotToUse: "Not for lengths that aren't on the picture (put them in the sheet). Never color alone for rough: always dashes and ±.",
        motion: "Selecting one turns it to the accent with a short ease. With Reduce Motion it changes at once.",
        snippet: """
        MeasurementCallout(from: a, to: b, value: Text("84 mm"), detail: Text("LiDAR ±2 mm"),
                           isRough: !hasLiDAR, isSelected: selected == .width)
        """,
        stage: .inline(minHeight: 480), backdrop: .plain, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        MeasurementStage(context: context)
    }

    static let pins = GalleryEntry(
        id: "kit.capture-ar-pins", name: "AR Pins",
        summary: "Labels on points in the room, on leader lines, that follow as the phone moves.",
        group: .mediaAndCapture, layer: .component, status: .needsReview,
        variants: [Variant("part", "Notes on the Part"), Variant("desk", "Around the Desk"),
                   Variant("crowded", "Close Together", note: "Labels lean away from their nearest neighbor.")],
        controls: [.textLength, .captureFeed, .captureDrift],
        rules: [48, 43, 19, 35, 41],
        builtFrom: ["CapturePinsOverlay", "CapturePin", ".glassEffect(.regular.interactive(), in:)", "Path",
                    ".transition(.blurReplace)", ".sensoryFeedback(.selection, trigger:)"],
        usedIn: ["Create › Part (notes)", "Check fit in AR (later)"],
        whenToUse: "Naming points on the part or in the room: a worn edge, where a hole goes, what will be reprinted. Tap a label for its detail; the selected one takes the accent.",
        whenNotToUse: "Not for more than a handful at once, and not for measurements (use callouts).",
        motion: "A selected label grows to show its detail. With Reduce Motion it appears at once.",
        snippet: """
        CapturePinsOverlay(pins: notes.map { CapturePin(id: $0.id, anchor: project($0.point),
                                                       title: Text($0.title), detail: Text($0.detail)) },
                           selection: $selected)
        """,
        stage: .inline(minHeight: 480), backdrop: .plain, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        PinsStage(context: context)
    }

    static let boundingBox = GalleryEntry(
        id: "kit.capture-bounding-box", name: "Bounding Box",
        summary: "A box around the part, its hidden edges dashed, with its size.",
        group: .mediaAndCapture, layer: .component, status: .needsReview,
        variants: [Variant("size", "With Size"), Variant("orbit", "Walking Around", note: "The phone walks around the bin; the box follows it."),
                   Variant("box", "Box Only"), Variant("locked", "Locked")],
        controls: [.captureFeed, .captureDrift],
        rules: [48, 42, 35, 41],
        builtFrom: ["CaptureBoundingBox", "CaptureScene.subjectBox(from:in:)", "Path", ".glassEffect(.regular, in: .capsule)"],
        usedIn: ["Create › Part", "Create › Scan"],
        whenToUse: "Showing the part the camera has found and its overall size, before or after measuring. Lock it (the accent) once the person confirms the part.",
        whenNotToUse: "Not over Object Capture's view, which has its own box.",
        motion: "Follows the part every frame; locking turns it to the accent. With Reduce Motion the color changes at once.",
        snippet: """
        let box = CaptureScene.subjectBox(from: viewpoint, in: size)
        CaptureBoundingBox(corners: box.corners, hidden: box.hidden, size: Text("84 × 42 × 35 mm"))
        """,
        stage: .inline(minHeight: 480), backdrop: .plain, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        BoundingBoxStage(context: context)
    }

    static let countdown = GalleryEntry(
        id: "kit.capture-countdown", name: "Countdown",
        summary: "A self-timer before a photo: seconds counting down in a draining ring.",
        group: .mediaAndCapture, layer: .component, status: .needsReview,
        variants: [Variant("three", "3 Seconds"), Variant("ten", "10 Seconds")],
        controls: [.captureFeed],
        rules: [48, 35, 39, 43],
        builtFrom: ["CaptureCountdown", "Gauge(value:in:)", "RingGaugeStyle", ".contentTransition(.numericText(countsDown:))",
                    ".glassEffect(.regular, in: .circle)", ".sensoryFeedback(.selection, trigger:)"],
        usedIn: ["Create › Part (timer)"],
        whenToUse: "Taking a photo with both hands busy or the phone on a stand. Start and Cancel are buttons; the count ticks a haptic each second.",
        whenNotToUse: "Not for waiting on the app (use a progress view).",
        motion: "The number rolls down and the ring drains. With Reduce Motion the number fades; the ring still drains, since it's the information.",
        snippet: """
        CaptureCountdown(remaining: seconds, total: 3)
        // or any gauge: Gauge(value: left, in: 0...3) { … } currentValueLabel: { … }.gaugeStyle(.ring(tint: .white))
        """,
        stage: .inline(minHeight: 480), backdrop: .plain, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        CountdownStage(context: context)
    }

    static let level = GalleryEntry(
        id: "kit.capture-level", name: "Level",
        summary: "Is the phone level? A horizon that joins into one line, or crosses that meet from above.",
        group: .mediaAndCapture, layer: .component, status: .needsReview,
        variants: [Variant("horizon", "Horizon"), Variant("above", "From Above")],
        controls: [.captureFeed, .count("roll", "Tilt (°)", -20...20, initial: 6), .toggle("live", "Phone moving", true)],
        rules: [48, 42, 39],
        builtFrom: ["CaptureLevel", "Gauge(value:in:)", "LevelGaugeStyle", "Canvas", ".sensoryFeedback(.impact(weight: .light), trigger:)"],
        usedIn: ["Create › Part (photos for measuring)"],
        whenToUse: "Photos that measure from the picture: a level horizon or a phone flat over the part keeps lengths true. Level, the line joins and turns the accent with a tap.",
        whenNotToUse: "Not when ARKit measures in 3D, where tilt doesn't matter.",
        motion: "The line follows the phone. With Reduce Motion it still follows (it's the reading).",
        snippet: "CaptureLevel(roll: motion.roll)",
        stage: .inline(minHeight: 480), backdrop: .plain, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        LevelStage(context: context)
    }

    static let focus = GalleryEntry(
        id: "kit.capture-focus-exposure", name: "Focus and Exposure",
        summary: "Tap to focus, drag to brighten, hold to lock, and the mark when focus follows the part.",
        group: .mediaAndCapture, layer: .component, status: .needsReview,
        variants: [Variant("tap", "Tap and Drag"), Variant("lock", "AE/AF Lock", note: "Touch and hold the picture, or use Lock."),
                   Variant("subject", "Subject Held")],
        controls: [.captureFeed],
        rules: [48, 42, 43, 39],
        builtFrom: ["FocusExposureOverlay", "CaptureFocusMark", ".exposureAdjusted(_:)", ".onLongPressGesture", "Toggle",
                    ".toggleStyle(.button)", ".buttonStyle(.glass)", ".accessibilityAction(named:)"],
        usedIn: ["Create › Part"],
        whenToUse: "Letting the person choose what's sharp and how bright, as Camera does; locking both for a series of measurements; showing that focus is following the part.",
        whenNotToUse: "Not under Object Capture, which manages its own focus.",
        motion: "The square settles where you tap and dims when you stop; locking turns it to the accent with a tap of haptics. With Reduce Motion it appears in place.",
        snippet: """
        feed.exposureAdjusted(exposure)
            .overlay { FocusExposureOverlay(focus: $focus, exposure: $exposure) }
        CaptureFocusMark(.locked, label: Text("AE/AF Lock"))
        """,
        stage: .inline(minHeight: 480), backdrop: .plain, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        FocusStage(context: context)
    }

    static let badges = GalleryEntry(
        id: "kit.capture-badges", name: "Status Badges",
        summary: "Small statuses on the feed: depth source, Macro, low light, a warm phone.",
        group: .mediaAndCapture, layer: .component, status: .needsReview,
        variants: [Variant("feed", "On the Feed"), Variant("all", "Every Badge")],
        controls: [.textLength, .captureFeed, .toggle("macro", "Macro", true), .toggle("lowLight", "Low light"),
                   .toggle("warm", "Warm phone")],
        rules: [48, 42, 32, 36, 41],
        builtFrom: ["CaptureBadge", "Label", ".labelStyle(.captureBadge(_:))", "CapsuleLabelStyle", ".glassEffect(.regular, in: .capsule)", ".symbolEffect(.bounce, value:)",
                    ".symbolRenderingMode(.hierarchical)", "Tokens.Color.Status.warning"],
        usedIn: ["Create › Part", "Create › Scan"],
        whenToUse: "Quiet facts about the capture at the top edge: where depth comes from and how exact it is, a feature that's on (Macro, in the accent), and conditions worth fixing (low light, warm phone) in the caution color with their own symbol.",
        whenNotToUse: "Not for instructions (coaching) or errors that stop the camera (states).",
        motion: "A badge's symbol bounces once as it arrives and the row reflows. With Reduce Motion they appear at once.",
        snippet: """
        Label("LiDAR ±2 mm", systemImage: "dot.radiowaves.forward").labelStyle(.captureBadge())
        Label("Macro", systemImage: "camera.macro").labelStyle(.captureBadge(.on))
        CaptureBadge(Text("Low light"), systemImage: "moon.fill", tone: .caution)   // bounces in
        """,
        stage: .inline(minHeight: 480), backdrop: .plain, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        BadgesStage(context: context)
    }

    static let looks = GalleryEntry(
        id: "kit.capture-mesh-depth", name: "Mesh and Depth Looks",
        summary: "The LiDAR mesh and depth map as looks over the feed, with the depth legend.",
        group: .mediaAndCapture, layer: .pattern, status: .needsReview,
        variants: [Variant("mesh", "Mesh"), Variant("quiet", "Quiet Mesh"),
                   Variant("depth", "Depth Map", note: "Near is warm, far is cool; hatched where the sensor isn't sure."),
                   Variant("off", "Off")],
        controls: [.captureFeed, .count("coverage", "Seen (%)", 0...100, initial: 70), .toggle("confidence", "Confidence", true),
                   .captureDrift],
        rules: [48, 32, 42, 33, 39],
        builtFrom: ["CaptureFeed(overlay:)", "CaptureMeshLook", "DepthLegend", "HeatScale", "Canvas",
                    "GraphicsContext.drawLayer"],
        usedIn: ["Create › Part (depth view)", "Create › Scan"],
        whenToUse: "Showing what the depth sensor sees: the mesh while scanning (fainter while aiming), the depth map to check a measurement. These are placeholder drawings of CaptureKit's RealityKit renderers; `CaptureMeshLook` carries the values both use.",
        whenNotToUse: "Not on phones without LiDAR (offer the fallback instead), and never in the accent: depth is data (rule 32).",
        motion: "The mesh grows as more is seen and follows the phone. With Reduce Motion it still follows; nothing else moves.",
        snippet: """
        CaptureFeed(overlay: .mesh(.quiet), coverage: seen)
        DepthLegend(near: Text("15 cm"), far: Text("60 cm"), lowConfidence: Text("Not sure"))
        """,
        stage: .inline(minHeight: 480), backdrop: .plain, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        LooksStage(context: context)
    }
}

// MARK: - Coaching

private struct CoachingStage: View {
    let context: EntryContext
    @State private var step = 0
    @Environment(\.isGallerySnapshot) private var isSnapshot
    @Environment(\.forgeMotion) private var motion

    private var hints: [CaptureHint] {
        switch context.variant {
        case "guide": [.named("closer")]
        case "caution": [.named("light")]
        case "done": [.named("done")]
        case "every-tone": [.named("walk"), .named("slow"), .named("done")]
        default: CaptureHint.all
        }
    }

    private var current: CaptureHint { hints[step % hints.count] }

    private func shown(_ hint: CaptureHint) -> CaptureHint {
        var hint = hint
        if !context.flag("distance") { hint.distance = nil }
        return hint
    }

    var body: some View {
        CaptureStage(context: context, condition: context.variant == "every-tone" ? .daylight : current.condition) { size, view in
            VStack(spacing: Tokens.Spacing.s) {
                if context.variant == "every-tone" {
                    ForEach(hints) { context.coaching(shown($0)) }
                } else {
                    context.coaching(shown(current))
                        .id(current.id)
                        .transition(motion.transition(AnyTransition(.blurReplace)))
                }
            }
            .padding(Tokens.Spacing.l)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .paced(.forge(duration: Tokens.Motion.Duration.slow), value: step)
        }
        .task(id: context.variant) {
            step = 0
            guard context.variant == "sequence", !isSnapshot else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(max(1.2, motion.duration(2.6))))
                step += 1
            }
        }
        .accessibilityAction(named: Text("Next Hint")) { step += 1 }
    }
}

// MARK: - Guide frame

private struct GuideFrameStage: View {
    let context: EntryContext
    @State private var tour: GuideFrame.Phase = .searching
    @Environment(\.isGallerySnapshot) private var isSnapshot
    @Environment(\.forgeMotion) private var motion

    private var phase: GuideFrame.Phase {
        if context.variant == "finding" { return tour }
        return switch context.choice("phase") {
        case "Searching": .searching
        case "Locked": .locked
        default: .aligned
        }
    }

    var body: some View {
        CaptureStage(context: context) { size, view in
            switch context.variant {
            case "crosshair":
                Reticle(.target)
                    .frame(width: Tokens.Size.hitTarget * 1.4, height: Tokens.Size.hitTarget * 1.4)
                    .position(x: size.width / 2, y: size.height / 2)
            case "corners":
                Reticle(.corners)
                    .padding(Tokens.Spacing.xxl)
            default:
                let target = phase == .searching
                    ? CGRect(x: size.width * 0.2, y: size.height * 0.28, width: size.width * 0.6, height: size.height * 0.44)
                    : view.subjectFrame(in: size)
                GuideFrame(phase: phase, label: phase == .searching ? Text(context.text("Looking for the part"))
                                                                    : Text(context.text("Storage bin", long: "Storage bin, 2 × 1")))
                    .frame(width: target.width, height: target.height)
                    .position(x: target.midX, y: target.midY)
                    .paced(.forge(duration: Tokens.Motion.Duration.slow), value: phase, moves: true)
            }
        }
        .task(id: context.variant) {
            tour = .searching
            guard context.variant == "finding", !isSnapshot else { return }
            let order: [GuideFrame.Phase] = [.searching, .aligned, .locked]
            var index = 0
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(max(1, motion.duration(2.2))))
                index = (index + 1) % order.count
                tour = order[index]
            }
        }
    }
}

// MARK: - Coverage ring

private struct CoverageRingStage: View {
    let context: EntryContext
    @Environment(\.isGallerySnapshot) private var isSnapshot

    private var sideCount: Int { context.count("sides") }

    /// Coverage per side, filled clockwise from the front up to the Covered control's share.
    private var staticSides: [Double] {
        if context.state == .empty { return Array(repeating: 0, count: sideCount) }
        switch context.variant {
        case "complete": return Array(repeating: 1, count: sideCount)
        case "thin":
            return (0..<sideCount).map { [1, 1, 0.3, 1, 0.25, 1, 1, 0.8][$0 % 8] }
        default:
            let filled = Double(context.count("covered")) / 100 * Double(sideCount)
            return (0..<sideCount).map { min(max(filled - Double($0), 0), 1) }
        }
    }

    private var top: Double {
        if context.state == .empty { return 0 }
        return context.variant == "complete" ? 1 : context.variant == "thin" ? 0.2 : 0.5
    }

    private var thinSummary: Text? {
        let thin = staticSides.enumerated().filter { $0.element > 0 && $0.element < 0.5 }
        guard !thin.isEmpty || top < 0.5 else { return nil }
        return Text(context.text("\(thin.count + (top < 0.5 ? 1 : 0)) thin sides, including the top",
                                 long: "\(thin.count + (top < 0.5 ? 1 : 0)) sides need more photos, including the top"))
    }

    var body: some View {
        let walks = context.variant == "walk" && !isSnapshot
        CaptureStage(context: context, base: CaptureViewpoint(yaw: -24, elevation: 34, distance: 300), orbits: walks) { size, view in
            let sides: [Double] = walks
                ? (0..<sideCount).map { side in
                    let progress = ((view.yaw + 24) / 360).truncatingRemainder(dividingBy: 1.5) * Double(sideCount)
                    return min(max(progress - Double(side) + 0.5, 0), 1)
                }
                : staticSides
            let heading = ((view.yaw.truncatingRemainder(dividingBy: 360)) + 360).truncatingRemainder(dividingBy: 360)
            if context.variant == "flat" {
                CoverageRing(sides: sides, top: top, heading: heading, summary: thinSummary)
                    .frame(width: Tokens.Size.hitTarget * 2.6)
                    .padding(Tokens.Spacing.l)
                    .glassEffect(.regular, in: .circle)
                    .padding(Tokens.Spacing.m)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
            } else {
                let base = view.point(0, 0, 0, in: size)
                let ringWidth = view.subjectFrame(in: size, padding: 0).width * 1.9
                CoverageRing(sides: sides, top: walks ? min(1, (view.yaw + 24) / 540) : top, heading: heading, tilted: true,
                             summary: thinSummary)
                    .frame(width: ringWidth)
                    .position(x: base.x, y: base.y - Tokens.Spacing.s)
                    .allowsHitTesting(false)
                context.coaching(sides.allSatisfy { $0 >= 1 } ? .named("done") : .named("walk"))
                    .padding(Tokens.Spacing.l)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
        }
    }
}

// MARK: - Measurement

private struct MeasurementStage: View {
    let context: EntryContext
    @State private var tapped: String?

    private var selected: String? {
        if let tapped { return tapped }
        if context.variant == "selected" { return "Width" }
        let choice = context.choice("selected")
        return choice == "None" ? nil : choice
    }

    var body: some View {
        let rough = context.variant == "rough"
        CaptureStage(context: context) { size, view in
            let readings: [(String, Int, Int, Double, Double)] = context.variant == "single"
                ? [("Width", 0, 1, 84, 1)]
                : [("Width", 0, 1, 84, 1), ("Height", 3, 7, 35, -1), ("Depth", 5, 6, 42, 1)]
            ForEach(readings, id: \.0) { reading in
                MeasurementCallout(from: view.corner(reading.1, in: size), to: view.corner(reading.2, in: size),
                                   value: Text(context.captureLength(reading.3)),
                                   detail: Text(rough ? context.captureTolerance(8, source: context.text("Plane"))
                                                      : context.captureTolerance(2)),
                                   isRough: rough, isSelected: selected == reading.0, labelSide: reading.4)
                    .accessibilityAction(named: Text(context.text("Select"))) { tapped = reading.0 }
            }
            if rough {
                CaptureBadge(Text(context.text("No LiDAR: measured from the desk", long: "This iPhone has no LiDAR, so lengths come from the desk's plane")),
                             systemImage: "square.dashed", tone: .caution)
                    .padding(Tokens.Spacing.m)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
        }
        .overlay(alignment: .bottom) {
            if context.variant != "single" {
                Picker(context.text("Selected"), selection: Binding(get: { selected ?? "None" }, set: { tapped = $0 })) {
                    ForEach(["None", "Width", "Depth", "Height"], id: \.self) { Text(context.text($0)).tag($0) }
                }
                .pickerStyle(.segmented)
                .padding(Tokens.Spacing.xs)
                .glassEffect(.regular, in: .capsule)
                .environment(\.colorScheme, .dark)
                .padding(Tokens.Spacing.m)
            }
        }
    }
}

// MARK: - Pins

private struct PinsStage: View {
    let context: EntryContext
    @State private var selection: String?

    var body: some View {
        CaptureStage(context: context) { size, view in
            CapturePinsOverlay(pins: pins(view, size), selection: $selection)
        }
        .onAppear { selection = context.variant == "part" ? "tab" : nil }
    }

    private func pins(_ view: CaptureViewpoint, _ size: CGSize) -> [CapturePin] {
        switch context.variant {
        case "desk":
            return [CapturePin(id: "lid", anchor: view.point(0, 0, 35, in: size), title: Text(context.text("Lid goes here")),
                               detail: Text(context.text("Print a lid to fit this rim", long: "Print a snap-on lid sized to this rim")),
                               systemImage: "square.on.square.dashed"),
                    CapturePin(id: "mat", anchor: view.point(-150, -100, 0, in: size), title: Text(context.text("Cutting mat")),
                               detail: Text(context.text("Grid squares are \(context.captureLength(10))")), systemImage: "squareshape.split.3x3"),
                    CapturePin(id: "space", anchor: view.point(130, 40, 0, in: size), title: Text(context.text("Room for a second bin")),
                               detail: Text(context.captureBinSize), systemImage: "plus.square.dashed")]
        case "crowded":
            return [CapturePin(id: "a", anchor: view.corner(4, in: size), title: Text(context.text("Corner A"))),
                    CapturePin(id: "b", anchor: view.point(-30, -21, 35, in: size), title: Text(context.text("Notch"))),
                    CapturePin(id: "c", anchor: view.point(-10, -21, 30, in: size), title: Text(context.text("Label tab"))),
                    CapturePin(id: "d", anchor: view.point(15, -21, 33, in: size), title: Text(context.text("Seam")))]
        default:
            return [CapturePin(id: "tab", anchor: view.point(-20, -21, 30, in: size), title: Text(context.text("Label tab")),
                               detail: Text(context.text("Keep it on the copy", long: "Keep the label tab on the reprinted copy")),
                               systemImage: "tag"),
                    CapturePin(id: "edge", anchor: view.corner(5, in: size), title: Text(context.text("Worn edge")),
                               detail: Text(context.text("Round it by \(context.captureLength(1))")), systemImage: "exclamationmark.triangle"),
                    CapturePin(id: "base", anchor: view.point(-42, 0, 4, in: size), title: Text(context.text("Gridfinity base")),
                               detail: Text(context.text("Standard 42 mm grid", long: "Fits the standard 42 mm Gridfinity grid")),
                               systemImage: "square.grid.2x2")]
        }
    }
}

// MARK: - Bounding box

private struct BoundingBoxStage: View {
    let context: EntryContext
    @Environment(\.isGallerySnapshot) private var isSnapshot

    var body: some View {
        CaptureStage(context: context, orbits: context.variant == "orbit" && !isSnapshot) { size, view in
            let box = CaptureScene.subjectBox(from: view, in: size)
            CaptureBoundingBox(corners: box.corners, hidden: box.hidden,
                               size: context.variant == "box" ? nil : Text(context.captureBinSize),
                               isLocked: context.variant == "locked")
        }
    }
}

// MARK: - Countdown

private struct CountdownStage: View {
    let context: EntryContext
    @State private var remaining: Int?
    @State private var flashes = 0
    @Environment(\.forgeMotion) private var motion

    private var total: Int { context.variant == "ten" ? 10 : 3 }

    var body: some View {
        CaptureStage(context: context) { size, view in
            ZStack {
                CaptureCountdown(remaining: remaining ?? total, total: total)
                    .opacity(remaining == nil ? 0.55 : 1)
                VStack {
                    Spacer()
                    Button(remaining == nil ? context.text("Start Timer") : context.text("Cancel"),
                           systemImage: remaining == nil ? "timer" : "xmark") {
                        remaining = remaining == nil ? total : nil
                    }
                    .buttonStyle(.glass)
                    .controlSize(.large)
                    .padding(Tokens.Spacing.l)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .overlay { Color.white.opacity(flashes.isMultiple(of: 2) ? 0 : 0.8).allowsHitTesting(false) }
        .task(id: remaining) {
            guard let left = remaining else { return }
            try? await Task.sleep(for: .seconds(max(0.2, motion.duration(1))))
            guard !Task.isCancelled else { return }
            if left > 1 {
                remaining = left - 1
            } else {
                remaining = nil
                withAnimation(motion.resolve(.easeOut(duration: Tokens.Motion.Duration.quick))) { flashes += 1 }
                try? await Task.sleep(for: .seconds(Tokens.Motion.Duration.quick))
                withAnimation(motion.resolve(.easeIn(duration: Tokens.Motion.Duration.standard))) { flashes += 1 }
            }
        }
        .sensoryFeedback(.impact(weight: .heavy), trigger: flashes) { _, new in !new.isMultiple(of: 2) }
    }
}

// MARK: - Level

private struct LevelStage: View {
    let context: EntryContext
    @Environment(\.isGallerySnapshot) private var isSnapshot

    var body: some View {
        let above = context.variant == "above"
        let base = above ? CaptureViewpoint(yaw: 0, elevation: 84, distance: 280) : CaptureViewpoint(yaw: -10, elevation: 22, distance: 300)
        CaptureStage(context: context, base: base) { size, view in
            if context.flag("live") && !isSnapshot {
                TimelineView(.animation(minimumInterval: 1.0 / 30)) { timeline in
                    let t = timeline.date.timeIntervalSinceReferenceDate
                    level(roll: sin(t * 0.7) * 9 * max(0, sin(t * 0.23)), pitch: cos(t * 0.6) * 5 * max(0, sin(t * 0.23)), above: above)
                }
            } else {
                level(roll: Double(context.count("roll")), pitch: Double(context.count("roll")) / 2, above: above)
            }
        }
    }

    private func level(roll: Double, pitch: Double, above: Bool) -> some View {
        CaptureLevel(roll: roll, pitch: pitch, facingDown: above)
    }
}

// MARK: - Focus and exposure

private struct FocusStage: View {
    let context: EntryContext
    @State private var focus: UnitPoint?
    @State private var exposure = 0.0
    @State private var locked = false

    var body: some View {
        CaptureStage(context: context) { size, view in
            switch context.variant {
            case "lock":
                let point = focus.map { CGPoint(x: $0.x * size.width, y: $0.y * size.height) } ?? view.point(0, -21, 18, in: size)
                ZStack {
                    Color.clear.contentShape(.rect)
                        .onTapGesture { location in
                            locked = false
                            focus = UnitPoint(x: location.x / size.width, y: location.y / size.height)
                        }
                        .onLongPressGesture(minimumDuration: 0.5) { locked = true }
                    CaptureFocusMark(locked ? .locked : .focusing, label: Text(context.text("AE/AF Lock")))
                        .frame(width: Tokens.Size.hitTarget * 1.6, height: Tokens.Size.hitTarget * 1.6)
                        .position(point)
                        .allowsHitTesting(false)
                    // Words, as Camera says its lock; white at rest, the tint only while locked (rule 48).
                    Toggle(isOn: $locked) { Label(context.text("Lock Focus"), systemImage: locked ? "lock.fill" : "lock") }
                        .toggleStyle(.button)
                        .buttonStyle(.glass)
                        .labelStyle(.titleAndIcon)
                        .foregroundStyle(locked ? AnyShapeStyle(.tint) : AnyShapeStyle(.white))
                        .contentTransition(.symbolEffect(.replace))
                        .padding(Tokens.Spacing.l)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                }
            case "subject":
                let frame = view.subjectFrame(in: size, padding: Tokens.Spacing.s)
                CaptureFocusMark(.tracking, label: Text(context.text("Subject held")))
                    .frame(width: frame.width, height: frame.height)
                    .position(x: frame.midX, y: frame.midY)
                CaptureBadge(Text(context.text("Focus follows the part")), systemImage: "scope", tone: .on)
                    .padding(Tokens.Spacing.m)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            default:
                FocusExposureOverlay(focus: $focus, exposure: $exposure)
                if focus == nil {
                    context.coaching(CaptureHint(id: "tap", text: "Tap to focus · drag to brighten",
                                                 long: "Tap the part to focus on it, then drag up or down to brighten it",
                                                 systemImage: "hand.tap", tone: .guide))
                        .padding(Tokens.Spacing.l)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        .allowsHitTesting(false)
                }
            }
        }
        .exposureAdjusted(context.variant == "tap" ? exposure : 0)
    }
}

// MARK: - Badges

private struct BadgesStage: View {
    let context: EntryContext
    @Environment(\.forgeMotion) private var motion

    var body: some View {
        CaptureStage(context: context, condition: context.flag("lowLight") ? .dim : .daylight) { size, view in
            Group {
                if context.variant == "all" {
                    VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                        CaptureBadge(Text(context.captureTolerance(2)), systemImage: "dot.radiowaves.forward")
                        CaptureBadge(Text(context.captureTolerance(8, source: context.text("Plane"))), systemImage: "square.dashed")
                        CaptureBadge(Text(context.text("Macro")), systemImage: "camera.macro", tone: .on)
                        CaptureBadge(Text(context.text("Subject held")), systemImage: "scope", tone: .on)
                        CaptureBadge(Text(context.text("Low light", long: "Low light: turn on a light")), systemImage: "moon.fill", tone: .caution)
                        CaptureBadge(Text(context.text("Warm phone", long: "Phone is warm: the mesh is off")),
                                     systemImage: "thermometer.high", tone: .caution)
                        CaptureBadge(Text(context.text("Recording")), systemImage: "record.circle", tone: .caution)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                } else {
                    FlowLayout(spacing: Tokens.Spacing.s) {
                        CaptureBadge(Text(context.captureTolerance(2)), systemImage: "dot.radiowaves.forward")
                        if context.flag("macro") {
                            CaptureBadge(Text(context.text("Macro")), systemImage: "camera.macro", tone: .on)
                                .transition(motion.transition(AnyTransition(.blurReplace)))
                        }
                        if context.flag("lowLight") {
                            CaptureBadge(Text(context.text("Low light")), systemImage: "moon.fill", tone: .caution)
                                .transition(motion.transition(AnyTransition(.blurReplace)))
                        }
                        if context.flag("warm") {
                            CaptureBadge(Text(context.text("Warm phone", long: "Phone is warm: the mesh is off")),
                                         systemImage: "thermometer.high", tone: .caution)
                                .transition(motion.transition(AnyTransition(.blurReplace)))
                        }
                    }
                    .padding(Tokens.Spacing.m)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                }
            }
            .paced(value: [context.flag("macro"), context.flag("lowLight"), context.flag("warm")])
        }
    }
}

// MARK: - Mesh and depth

private struct LooksStage: View {
    let context: EntryContext

    private var overlay: CaptureFeed.Overlay {
        switch context.variant {
        case "mesh": .mesh(.standard)
        case "quiet": .mesh(.quiet)
        case "depth": .depth(showsConfidence: context.flag("confidence"))
        default: .none
        }
    }

    var body: some View {
        CaptureStage(context: context, overlay: overlay, coverage: Double(context.count("coverage")) / 100) { size, view in
            VStack {
                if context.variant == "depth" {
                    DepthLegend(near: Text(context.length(150, fractionDigits: 0)), far: Text(context.length(600, fractionDigits: 0)),
                                lowConfidence: context.flag("confidence") ? Text(context.text("Not sure", long: "The sensor isn't sure here")) : nil)
                } else if context.variant != "off" {
                    CaptureBadge(Text(context.text("\(context.count("coverage"))% seen", long: "\(context.count("coverage"))% of the desk seen")),
                                 systemImage: "cube.transparent")
                }
            }
            .padding(Tokens.Spacing.m)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
        }
    }
}
