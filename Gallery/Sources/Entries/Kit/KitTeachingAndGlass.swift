// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import TipKit

// The kit's teaching, feedback and backdrop pieces: What's New, the filtered empty state,
// the compact tip style, the motion policy and the backdrops.

extension KitEntries {
    static let whatsNewSheet = GalleryEntry(
        id: "kit.whats-new-sheet", name: "What's New Sheet",
        summary: "A large title, the new features as icon-tile rows, and Continue at the bottom.",
        group: .presentations, layer: .component, status: .draft,
        variants: [Variant("open", "With Open Buttons"), Variant("plain", "Features Only")],
        states: [.full],
        controls: [.textLength, .count("features", "Features", 1...6, initial: 3)],
        rules: [15, 24, 36, 39],
        builtFrom: ["WhatsNewSheet", ".sheet", "IconTile", ".safeAreaBar(edge: .bottom)", ".actionButton(.primary, fillsWidth: true)",
                    ".paced", "FeatureLabelStyle"],
        usedIn: ["Gallery: What's New in the Gallery", "First launch after an update"],
        whenToUse: "Once, after an update with features worth showing, each with a way to try it.",
        whenNotToUse: "Teaching one control (use a tip), onboarding steps, or news that isn't about the app.",
        motion: "The sheet rises; the rows rise and fade in one after another. With Reduce Motion they appear together.",
        snippet: """
        .sheet(isPresented: $showsWhatsNew) {
            WhatsNewSheet(title: Text("What's New"), features: features,
                          openTitle: Text("Open"), continueTitle: Text("Continue")) { showsWhatsNew = false }
        }
        """,
        stage: .screen, backdrop: .plain, branchesAtRegularWidth: true
    ) { context in
        WhatsNewStage(context: context)
    }

    static let filteredEmptyState = GalleryEntry(
        id: "kit.filtered-empty-state", name: "Filtered Empty State",
        summary: "What a filtered collection shows when nothing matches: the filters, and Clear Filters.",
        group: .feedbackAndTeaching, layer: .component,
        variants: [Variant("several", "Several Filters"), Variant("one", "One Filter")],
        states: [.full],
        controls: [.textLength],
        rules: [22, 23],
        builtFrom: ["FilteredEmptyState", "ContentUnavailableView", ".actionButton(.secondary)"],
        usedIn: ["Gallery: Browse (filters)", "Library", "Discover"],
        whenToUse: "A collection whose own filters leave nothing: say which are on and offer to clear them.",
        whenNotToUse: "A collection that's empty without filters (use ContentUnavailableView with the action that fills it), or search with no results (ContentUnavailableView.search).",
        motion: "Clearing the filters cross-fades to the results.",
        snippet: """
        FilteredEmptyState(title: Text("No Models Match"), filters: [Text("PETG"), Text("Under 1 hour")],
                           clearTitle: Text("Clear Filters")) { filters.removeAll() }
        """,
        stage: .inline(minHeight: 340)
    ) { context in
        FilteredEmptyStage(context: context)
    }

    static let compactTip = GalleryEntry(
        id: "kit.compact-tip", name: "Compact Tip",
        summary: "TipKit's tips in Thingforge's compact style, beside the control they teach.",
        group: .feedbackAndTeaching, layer: .component,
        variants: [Variant("inline", "Inline"), Variant("actions", "With a Link")],
        states: [.full],
        controls: [.textLength],
        rules: [27, 30, 43],
        builtFrom: ["TipView", "Tip", ".forgeTipStyle()", "CompactTipViewStyle", "TipViewStyle", ".tipBackground", "Tip.invalidate(reason:)"],
        usedIn: ["Gallery: environment bar (popover tip)", "Create", "Printer tab"],
        whenToUse: "Teaching one control, in place, once: an inline tip in the scrolling content, or a popover tip pointing at it.",
        whenNotToUse: "Anything someone needs in order to use the screen (put it on the screen), or several tips at once: they come one at a time.",
        motion: "TipKit fades the tip in and out; Close invalidates it so it stays gone.",
        snippet: """
        TipView(SliceTip())
        // once, at the root:
        .forgeTipStyle()
        """,
        stage: .inline(minHeight: 260)
    ) { context in
        CompactTipStage(context: context)
    }

    static let motionPolicy = GalleryEntry(
        id: "kit.motion-policy", name: "Motion Policy",
        summary: "Plays the kit's own motion at any speed, or its Reduce Motion version.",
        group: .feedbackAndTeaching, layer: .component,
        variants: [Variant("compare", "Speeds Side by Side"), Variant("follows", "Follows Tune")],
        states: [.full],
        controls: [.choice("animation", "Animation", ["Standard", "Decelerate", "Accelerate"])],
        rules: [38, 39, 40],
        builtFrom: ["MotionPolicy", ".motionPolicy(speed:reduced:)", ".paced(_:value:moves:)", "@Environment(\\.forgeMotion)",
                    "Animation.forge(duration:easing:)"],
        usedIn: ["Gallery: Tune's Motion speed", "Every kit animation (HorizontalMenu, What's New, the stage's Replay)"],
        whenToUse: "Every animation of the kit's own: `.paced(.forge(), value:)` instead of `.animation`, with `moves: true` when something moves or scales, and `motion.duration(_:)` for our own timers, so the speed and Reduce Motion reach them. Read `\\.forgeMotion`, never `accessibilityReduceMotion`.",
        whenNotToUse: "System transitions (sheets, navigation, menus): those follow the system on their own.",
        motion: "At 1× it plays the token's timing; Slow is 0.2×, five times slower; 0 finishes at once (`-ForgeMotionSpeed 0` in UI tests). Reduced, or the device's Reduce Motion, makes the change at once, whatever the speed.",
        snippet: """
        chip
            .offset(x: selected ? 0 : 40)
            .paced(.forge(duration: Tokens.Motion.Duration.slow), value: selected, moves: true)
        """,
        stage: .inline(minHeight: 300)
    ) { context in
        MotionPolicyStage(context: context)
    }

    static let backdrop = GalleryEntry(
        id: "kit.backdrop", name: "Backdrop",
        summary: "What sits behind a piece being judged: plain, grouped, two photos and a busy texture.",
        group: .glassAndOverlays, layer: .component,
        variants: BackdropKind.allCases.map { Variant($0.rawValue, $0.name) },
        states: [.full],
        rules: [33, 45, 54],
        builtFrom: ["Backdrop(_:)", "BackdropKind", "Canvas", "Backdrop.groupedBackground", "Backdrop.groupedSurface"],
        usedIn: ["Gallery: stage", "Gallery: cards", "Gallery: Foundations (glass)", "Snapshots"],
        whenToUse: "Behind a control or pattern being judged, above all glass: it has to read over real content, not only a plain page.",
        whenNotToUse: "In the app's screens: they sit on the system's backgrounds. The photos are drawn for the Gallery.",
        motion: "None; it's drawn the same every time, so snapshots match.",
        snippet: "ZStack { Backdrop(.photo); control.glassEffect() }",
        stage: .inline(minHeight: 280), backdrop: .plain
    ) { context in
        BackdropStage(context: context)
    }
}

// MARK: - What's New

private struct WhatsNewStage: View {
    let context: EntryContext
    @Environment(\.presentsOnAppear) private var presentsOnAppear
    @Environment(\.isGallerySnapshot) private var isSnapshot
    @Environment(\.forgeMotion) private var motion
    @State private var presented = false
    @State private var opened: String?

    private struct Sample {
        let id: String
        let title: String
        let detail: String
        let systemImage: String
        let color: Color
    }

    private static let samples: [Sample] = [
        Sample(id: "measure", title: "Measure", detail: "Measure a part with the camera, then model a fit around it.",
               systemImage: "ruler.fill", color: .orange),
        Sample(id: "scan", title: "Scan", detail: "Turn photos of an object into a model you can print.",
               systemImage: "camera.viewfinder", color: .blue),
        Sample(id: "generate", title: "Generate", detail: "Make brackets, bins and knobs from a few numbers.",
               systemImage: "wand.and.stars", color: .purple),
        Sample(id: "live", title: "Live Activity", detail: "Follow a print from the Lock Screen.",
               systemImage: "printer.fill", color: .green),
        Sample(id: "filament", title: "Filament", detail: "Keep track of every spool and what's left on it.",
               systemImage: "circle.circle.fill", color: .red),
        Sample(id: "search", title: "Search", detail: "Find models, prints and settings from one field.",
               systemImage: "magnifyingglass", color: .gray),
    ]

    var body: some View {
        VStack(spacing: Tokens.Spacing.l) {
            ContentUnavailableView {
                Label("Thingforge 1.2", systemImage: "sparkles")
            } description: {
                if let opened {
                    Text("Opened \(opened)")
                } else {
                    Text("What's New opens once, after an update.")
                }
            } actions: {
                Button("Show What's New") { presented = true }
                    .actionButton(.primary)
                    .accessibilityIdentifier(context.id("present"))
            }
        }
        .sheet(isPresented: $presented) {
            WhatsNewSheet(title: Text(context.text("What's New in Thingforge")), features: features,
                          openTitle: Text(context.text("Open")), continueTitle: Text(context.text("Continue"))) {
                presented = false
            }
            // The rows come in one after another; a snapshot shows them all arrived, as speed 0
            // does for UI tests, whenever its frame is drawn.
            .environment(\.forgeMotion, isSnapshot ? MotionPolicy(speed: 0, reduced: motion.reduced) : motion)
        }
        .onAppear { if presentsOnAppear { presented = true } }
    }

    private var features: [WhatsNewSheet.Feature] {
        Self.samples.prefix(context.count("features")).map { sample in
            let title = context.text(sample.title)
            return WhatsNewSheet.Feature(
                id: sample.id, title: Text(title), detail: Text(context.text(sample.detail)),
                systemImage: sample.systemImage, color: sample.color,
                open: context.variant == "open" ? { opened = title; presented = false } : nil)
        }
    }
}

// MARK: - Filtered empty state

private struct FilteredEmptyStage: View {
    let context: EntryContext
    @State private var filtered = true

    private var filters: [Text] {
        let all = [Text(verbatim: "PETG"), Text(context.text("Under 1 hour")), Text(verbatim: "CC0")]
        return context.variant == "one" ? [all[0]] : all
    }

    var body: some View {
        Group {
            if filtered {
                FilteredEmptyState(title: Text(context.text("No Models Match")), filters: filters,
                                   clearTitle: Text("Clear Filters")) { filtered = false }
                    .accessibilityIdentifier(context.id("empty"))
            } else {
                VStack(spacing: Tokens.Spacing.m) {
                    ForEach(Samples.models.prefix(4)) { KitEntries.ModelRow(model: $0, context: context) }
                    Button("Filter Again", systemImage: "line.3.horizontal.decrease") { filtered = true }
                        .actionButton(.secondary)
                        .accessibilityIdentifier(context.id("filter-again"))
                }
                .inCard()
                .frame(maxWidth: 480)
            }
        }
        .transition(.opacity)
        .paced(value: filtered)
    }
}

// MARK: - Compact tip

private struct GalleryTip: Tip {
    let key: String
    let titleText: String
    let messageText: String
    let link: String?

    var id: String { "gallery.kit.compact-tip.\(key)" }
    var title: Text { Text(titleText) }
    var message: Text? { Text(messageText) }
    var image: Image? { Image(systemName: "hand.tap") }
    var actions: [Action] {
        if let link { [Action(id: "learn", title: link)] } else { [] }
    }
    var options: [any TipOption] { [Tips.IgnoresDisplayFrequency(true)] }
}

private struct CompactTipStage: View {
    let context: EntryContext
    @Environment(\.isGalleryThumbnail) private var isThumbnail
    @State private var confirmsStop = false

    private var tip: GalleryTip {
        GalleryTip(key: context.variant,
                   titleText: context.text("Stop at once", long: "Stop the printer at once from here"),
                   messageText: context.text("Tap Emergency Stop, then confirm. Heaters and motors stop at once."),
                   link: context.variant == "actions" ? context.text("Learn More") : nil)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            TipView(tip)
                .accessibilityIdentifier(context.id("tip"))
            HStack {
                Text(context.text("Ender 3 Pro")).font(.headline)
                Spacer()
                Button(role: .destructive) { confirmsStop = true } label: {
                    Label { Text(context.text("Emergency Stop")) } icon: { Image(systemName: "exclamationmark.octagon.fill") }
                }
                .labelStyle(.iconOnly)
                .confirmationDialog(Text(context.text("Stop the printer now?")), isPresented: $confirmsStop,
                                    titleVisibility: .visible) {
                    Button(context.text("Emergency Stop"), role: .destructive) {}
                } message: {
                    Text(context.text("Heaters and motors stop at once."))
                }
            }
            .inCard(padding: Tokens.Spacing.m)
            Button("Show the Tip Again", systemImage: "arrow.counterclockwise") {
                Task { await tip.resetEligibility() }
            }
            .font(.footnote)
            .accessibilityIdentifier(context.id("reset"))
        }
        .forgeTipStyle()
        .frame(maxWidth: 480)
        .task(id: context.variant) {
            if !isThumbnail { await tip.resetEligibility() }
        }
    }
}

// MARK: - Motion policy

private struct MotionPolicyStage: View {
    static let speeds: [Double] = [2, 1, 0.5, MotionPolicy.slowSpeed]
    let context: EntryContext
    @Environment(\.isGalleryThumbnail) private var isThumbnail
    @Environment(\.forgeMotion) private var motion
    @State private var start = Date.now
    @State private var flips = 0

    private var easing: CubicBezier {
        switch context.choice("animation") {
        case "Decelerate": Tokens.Motion.Easing.decelerate
        case "Accelerate": Tokens.Motion.Easing.accelerate
        default: Tokens.Motion.Easing.standard
        }
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: Self.interval, paused: isThumbnail || motion.reduced)) { timeline in
            let ticks = Int(timeline.date.timeIntervalSince(start) / Self.interval)
            tracks(moved: !(ticks + flips).isMultiple(of: 2))
        }
    }

    private static let interval = 2.6

    private func tracks(moved: Bool) -> some View {
        VStack(spacing: Tokens.Spacing.l) {
            if context.variant == "follows" {
                track(label: Text("Tune: \(Text(motion.name))"), moved: moved)
            } else {
                ForEach(Self.speeds, id: \.self) { speed in
                    track(label: Text(MotionPolicy(speed: speed).name), moved: moved)
                        .environment(\.forgeMotion, MotionPolicy(speed: speed, reduced: motion.reduced))
                }
                track(label: Text("Reduced"), moved: moved).environment(\.forgeMotion, MotionPolicy(speed: 1, reduced: true))
            }
            Button(moved ? LocalizedStringKey("Play Back") : LocalizedStringKey("Play"), systemImage: "play.fill") { flips += 1 }
                .actionButton(.secondary)
                .accessibilityIdentifier(context.id("play"))
        }
        .frame(maxWidth: 480)
    }

    private func track(label: Text, moved: Bool) -> some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
            label.font(.subheadline.weight(.semibold))
            PacedTrack(moved: moved, easing: easing)
        }
    }
}

/// A print head crossing the bed: the kit's slow motion token, at the environment's speed.
private struct PacedTrack: View {
    let moved: Bool
    let easing: CubicBezier

    var body: some View {
        Capsule()
            .fill(.fill.tertiary)
            .frame(height: Tokens.Size.hitTarget * 0.75)
            .overlay(alignment: moved ? .trailing : .leading) {
                Image(systemName: "printer.fill")
                    .foregroundStyle(.white)
                    .padding(Tokens.Spacing.s)
                    .background(.tint, in: .circle)
                    .padding(Tokens.Spacing.xxs)
            }
            .paced(.forge(duration: Tokens.Motion.Duration.slow, easing: easing), value: moved, moves: true)
            .accessibilityElement()
            .accessibilityLabel(Text("Print head"))
            .accessibilityValue(moved ? Text("At the end") : Text("At the start"))
    }
}

// MARK: - Backdrop

private struct BackdropStage: View {
    let context: EntryContext

    var body: some View {
        let kind = BackdropKind(rawValue: context.variant) ?? .plain
        Backdrop(kind)
            .frame(height: 240)
            .overlay(alignment: .bottom) {
                HStack(spacing: Tokens.Spacing.m) {
                    Label(String(localized: kind.name), systemImage: kind.systemImage)
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, Tokens.Spacing.m)
                        .padding(.vertical, Tokens.Spacing.s)
                        .glassEffect()
                    Spacer()
                    Button("Share", systemImage: "square.and.arrow.up") {}
                        .labelStyle(.iconOnly)
                        .buttonStyle(.glass)
                        .buttonBorderShape(.circle)
                        .controlSize(.large)
                        .accessibilityIdentifier(context.id("glass-button"))
                }
                .padding(Tokens.Spacing.m)
            }
            .overlay(alignment: .topLeading) {
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                    Text(context.text("Benchy")).font(.headline)
                    Text(verbatim: "PLA · 14 g").font(.subheadline).foregroundStyle(.secondary)
                }
                .padding(Tokens.Spacing.m)
                .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.l))
                .padding(Tokens.Spacing.m)
            }
            .clipShape(.rect(cornerRadius: Tokens.Radius.xl))
            .frame(maxWidth: 520)
    }
}
