// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension RevealEntries {
    /// The states map onto the Gallery's tabs as: Loading is **Playing** (the print under way,
    /// with a transport to pause and scrub it), Full is **Done** (the subject at rest, exactly
    /// itself), and Disabled is **Reduced** (motion turned off: the Reduce Motion version).
    static let printedReveal = GalleryEntry(
        id: "kit.printed-reveal", name: "Printed Reveal",
        summary: "Any view printed in bead by bead behind a moving hot end, ending on the view itself.",
        group: .feedbackAndTeaching, layer: .pattern, status: .needsReview,
        variants: RevealSubject.allCases.map(\.variant),
        states: [.loading, .full, .disabled],
        controls: [
            .choice("technique", "Technique", PrintKnobs.Technique.allCases.map(\.label)),
            .choice("order", "Order", ["Auto", "By Layer", "By Object"]),
            .choice("duration", "Duration", RevealControls.durations.map(\.0), initial: "2.5 s"),
            .choice("layerHeight", "Layer height", ["Auto", "4", "6", "8", "12", "16", "24", "32"]),
            .choice("lineWidth", "Line width", RevealControls.lineWidths.map(\.0), initial: "85%"),
            .toggle("nozzle", "Nozzle", true),
            .choice("perspective", "Perspective depth", RevealControls.depths.map(\.0), initial: "Medium"),
            .choice("easing", "Easing", PrintKnobs.Easing.allCases.map(\.label)),
            .count("cooling", "Cooling layers", 0...12, initial: 6),
            .choice("hot", "Hot color", RevealControls.hotColors.map(\.0)),
            .choice("filament", "Filament", RevealControls.filamentNames),
            .toggle("finale", "Finale", true),
            .choice("endsAs", "Icon ends as", PrintKnobs.Ending.allCases.map(\.label)),
            .toggle("compare", "Every technique"),
            .textLength,
            .choice("typeface", "Typeface", RevealTypeface.allCases.map(\.rawValue)),
            .choice("symbol", "Symbol", RevealSymbol.allCases.map(\.rawValue)),
            .choice("shape", "Shape", RevealShape.allCases.map(\.rawValue)),
        ],
        rules: [34, 38, 39, 40, 42, 47],
        builtFrom: [".printedReveal(_:progress:)", "PrintedMark", "PrintKnobs", "TimelineView(.animation)", "Canvas",
                    "GraphicsContext.clip(to:)", "ImageRenderer", "MotionPolicy", "Slider", ".contentTransition(.symbolEffect(.replace))"],
        usedIn: ["The welcome's hero (PrintedMark)", "A print finishing", "An empty Library, as a part-printed still",
                 "The App Store preview video", "Gallery cards while their pictures arrive (PrintingPlaceholder)"],
        whenToUse: "Thingforge's own moments: the welcome, a print finishing, a title or the wordmark printing in once. A part-printed still (Progress around 60%) makes an empty state that invites the action that prints.",
        whenNotToUse: "Everyday screens, anything the person waits on, or a loop: it plays once, and the rows and buttons beside it work at once. Not for content that changes while it plays, nor for views UIKit draws (lists, fields). Widgets and Live Activities can't run it: use the still icon.",
        motion: "Prints at a constant speed, as a printer moves, for 2.5 s at 1× (Tokens.Motion.Duration.printedReveal), divided by the motion policy's speed. The hot end drops in, travels between beads, and lifts away; the newest layers glow and cool; the seams close into the subject; the finale's spark strikes from 0.2× through 1.15× to 1×. With Reduce Motion the finished subject fades in, and it never plays.",
        snippet: """
        // The welcome's hero: plays once at the motion policy's speed.
        PrintedMark()
            .frame(width: 120, height: 120)
            .accessibilityHidden(true)  // the title beside it says "Thingforge"

        // Any view, printed letter by letter; a progress holds one moment still.
        Text("Thingforge")
            .font(.system(.largeTitle, design: .rounded, weight: .heavy))
            .printedReveal(.text)
        ContentUnavailableView { Image(systemName: "cube.fill").printedReveal(progress: 0.6) } …
        """,
        stage: .inline(minHeight: 480), backdrop: .grouped,
        added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        PrintedRevealStage(context: context)
    }
}

/// The entry's controls as `PrintKnobs`.
enum RevealControls {
    static let durations: [(String, Double)] = [("1 s", 1), ("1.5 s", 1.5), ("2 s", 2), ("2.5 s", 2.5), ("3 s", 3), ("4 s", 4), ("5 s", 5)]
    static let lineWidths: [(String, Double)] = [("50%", 0.5), ("60%", 0.6), ("70%", 0.7), ("85%", 0.85), ("100%", 1)]
    static let depths: [(String, Double)] = [("Shallow", 0.25), ("Medium", 0.6), ("Deep", 1)]
    static let hotColors: [(String, Color)] = [
        ("Ember", Color(Tokens.Brand.Temperature.stop4)), ("Amber", Color(Tokens.Brand.Temperature.stop3)),
        ("Glow", Color(Tokens.Brand.emberGlow)), ("Accent", .accentColor),
    ]
    /// Steel, then the sample spools: a print's filament is the spool it's printed from.
    static var filamentNames: [String] { ["Steel"] + Samples.filaments.map(\.name) }

    static func filament(_ name: String) -> Color {
        Samples.filaments.first { $0.name == name }?.color ?? Color(Tokens.Brand.tertiary)
    }

    static func knobs(_ context: EntryContext, subject: RevealSubject, technique: PrintKnobs.Technique? = nil) -> PrintKnobs {
        let base: PrintKnobs = subject.isText ? .text : subject == .icon ? .mark : .standard
        var knobs = base
        knobs.technique = technique ?? PrintKnobs.Technique.allCases.first { $0.label == context.choice("technique") } ?? .reveal
        switch context.choice("order") {
        case "By Layer": knobs.order = .byLayer
        case "By Object": knobs.order = .byObject
        default: break
        }
        knobs.duration = durations.first { $0.0 == context.choice("duration") }?.1 ?? knobs.duration
        if let height = Double(context.choice("layerHeight")) { knobs.layerHeight = height }
        knobs.lineWidth = lineWidths.first { $0.0 == context.choice("lineWidth") }?.1 ?? knobs.lineWidth
        knobs.showsNozzle = context.flag("nozzle")
        knobs.perspective = depths.first { $0.0 == context.choice("perspective") }?.1 ?? 0.6
        knobs.easing = PrintKnobs.Easing.allCases.first { $0.label == context.choice("easing") } ?? .linear
        knobs.cooling = Double(context.count("cooling"))
        knobs.hot = hotColors.first { $0.0 == context.choice("hot") }?.1 ?? knobs.hot
        knobs.filament = filament(context.choice("filament"))
        knobs.finale = context.flag("finale")
        knobs.endsAs = PrintKnobs.Ending.allCases.first { $0.label == context.choice("endsAs") } ?? .mark
        return knobs
    }
}

extension PrintKnobs.Technique {
    /// The control's option: the technique's name, as the Controls panel shows options.
    var label: String { String(localized: name) }
}

extension PrintKnobs.Easing {
    var label: String { String(localized: name) }
}

extension PrintKnobs.Ending {
    var label: String { String(localized: name) }
}

/// The stage: the subject printing, and under it a transport (play or pause, and a slider that
/// scrubs through the print and its finale) with where the print has got to.
private struct PrintedRevealStage: View {
    let context: EntryContext

    @Environment(\.forgeMotion) private var motion
    @Environment(\.isGallerySnapshot) private var isSnapshot
    @Environment(\.horizontalSizeClass) private var widthClass
    @State private var clock = RevealClock()
    @State private var draft = ""
    @State private var words = ""

    /// A still for the pictures and snapshots: the print part-way, the hot end on the work.
    private static let snapshotProgress = 0.62

    private var subject: RevealSubject { RevealSubject(rawValue: context.variant) ?? .icon }
    private var knobs: PrintKnobs { RevealControls.knobs(context, subject: subject) }
    private var endsAsTile: Bool { subject == .icon && knobs.endsAs == .tile }
    private var total: Double { knobs.totalDuration(endsAsTile: endsAsTile) }
    private var side: Double { widthClass == .compact ? 220 : 280 }

    private var sampleWords: String {
        subject == .yourText ? context.text("Benchy", long: "Calibration Cube") : context.text("Thingforge", long: "Thingforge Workshop")
    }

    /// Everything that changes what's printed: a change prints it again from the start.
    private var printKey: String {
        [context.variant, context.state.rawValue, words, context.choice("typeface"), context.choice("symbol"),
         context.choice("shape"), "\(knobs.layerHeight)", "\(knobs.duration)", "\(knobs.order)", "\(knobs.technique)",
         "\(knobs.endsAs)", "\(context.flag("compare"))"].joined(separator: "|")
    }

    var body: some View {
        VStack(spacing: Tokens.Spacing.l) {
            if subject == .yourText {
                TextField("Words to print", text: $draft)
                    .textFieldStyle(.roundedBorder)
                    .submitLabel(.go)
                    .autocorrectionDisabled()
                    .frame(maxWidth: 320)
                    .onSubmit { words = draft.trimmingCharacters(in: .whitespaces) }
                    .accessibilityIdentifier(context.id("words"))
            }

            Group {
                if context.flag("compare") {
                    compareGrid
                } else {
                    print(knobs, side: side)
                }
            }
            .frame(minHeight: side)
            .id(printKey)

            if context.state == .loading {
                transport
            } else {
                Text(context.state == .full ? "At rest: the subject itself, exactly." : "Reduced: the finished subject fades in, and nothing moves.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .onAppear {
            draft = sampleWords
            words = sampleWords
            restart()
        }
        .onChange(of: printKey) { restart() }
        .task(id: clock) {
            // Stop the clock at rest, so nothing redraws a finished print.
            guard let remaining = clock.remaining(total: motion.duration(total)) else { return }
            try? await Task.sleep(for: .seconds(remaining))
            if !Task.isCancelled { clock.hold(1) }
        }
        .onChange(of: context.variant) {
            draft = sampleWords
            words = sampleWords
        }
    }

    /// The four techniques side by side, on one clock.
    private var compareGrid: some View {
        let columns = [GridItem(.adaptive(minimum: side * 0.55), spacing: Tokens.Spacing.l)]
        return LazyVGrid(columns: columns, spacing: Tokens.Spacing.l) {
            ForEach(PrintKnobs.Technique.allCases) { technique in
                VStack(spacing: Tokens.Spacing.xs) {
                    print(RevealControls.knobs(context, subject: subject, technique: technique), side: side * 0.55)
                    Text(technique.name).font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .frame(maxWidth: side * 1.4)
    }

    @ViewBuilder private func print(_ knobs: PrintKnobs, side: Double) -> some View {
        switch context.state {
        case .full:
            subjectView(knobs, side: side, progress: 1)
        case .disabled:
            subjectView(knobs, side: side, progress: nil)
                .environment(\.forgeMotion, MotionPolicy(speed: motion.speed, reduced: true))
        default:
            if isSnapshot {
                subjectView(knobs, side: side, progress: Self.snapshotProgress)
            } else if motion.reduced {
                // The device's Reduce Motion, or Tune's Reduced: the print never plays.
                subjectView(knobs, side: side, progress: nil)
            } else {
                TimelineView(.animation(paused: !clock.isPlaying)) { timeline in
                    subjectView(knobs, side: side, progress: clock.progress(at: timeline.date, total: motion.duration(total)))
                }
            }
        }
    }

    @ViewBuilder private func subjectView(_ knobs: PrintKnobs, side: Double, progress: Double?) -> some View {
        if subject == .icon {
            PrintedMark(knobs, progress: progress)
                .frame(width: side, height: side)
                .accessibilityIdentifier(context.id("mark"))
        } else {
            RevealSubjectView(subject: subject, words: words.isEmpty ? sampleWords : words,
                              symbol: RevealSymbol(rawValue: context.choice("symbol")) ?? .cube,
                              shape: RevealShape(rawValue: context.choice("shape")) ?? .star,
                              typeface: RevealTypeface(rawValue: context.choice("typeface")) ?? .rounded, side: side)
                .printedReveal(knobs, progress: progress)
                .accessibilityIdentifier(context.id("subject"))
        }
    }

    // MARK: The transport

    private var transport: some View {
        TimelineView(.animation(paused: !clock.isPlaying || isSnapshot)) { timeline in
            let progress = isSnapshot ? Self.snapshotProgress : clock.progress(at: timeline.date, total: motion.duration(total))
            VStack(spacing: Tokens.Spacing.xs) {
                HStack(spacing: Tokens.Spacing.m) {
                    Button {
                        toggle(at: progress)
                    } label: {
                        Label(clock.isPlaying ? "Pause" : progress >= 1 ? "Play Again" : "Play",
                              systemImage: clock.isPlaying ? "pause.fill" : progress >= 1 ? "arrow.counterclockwise" : "play.fill")
                            .labelStyle(.iconOnly)
                            .contentTransition(.symbolEffect(.replace))
                            .frame(minWidth: Tokens.Size.hitTarget, minHeight: Tokens.Size.hitTarget)
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .disabled(motion.reduced)
                    .accessibilityIdentifier(context.id("play"))

                    Slider(value: Binding(get: { progress }, set: { clock.hold($0) }), in: 0...1) {
                        Text("Progress")
                    } onEditingChanged: { editing in
                        if editing { clock.hold(progress) }
                    }
                    .accessibilityValue(Text(status(progress)))
                    .accessibilityIdentifier(context.id("progress"))
                }
                .frame(maxWidth: 420)

                Text(status(progress))
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText())
            }
        }
    }

    private func status(_ progress: Double) -> String {
        if motion.reduced { return String(localized: "Reduce Motion is on: it shows finished") }
        let speed = motion.speed == 1 ? "" : " · \(motion.speed.formatted(.number.precision(.fractionLength(0...2))))×"
        switch knobs.phase(at: progress, endsAsTile: endsAsTile) {
        case .printing:
            let printed = knobs.printed(at: progress, endsAsTile: endsAsTile).formatted(.percent.precision(.fractionLength(0)))
            return String(localized: "Printing \(printed)") + speed
        case .finishing:
            return (knobs.finale ? String(localized: "The strike") : String(localized: "Settling")) + speed
        case .done:
            return String(localized: "Done") + speed
        }
    }

    private func toggle(at progress: Double) {
        if clock.isPlaying {
            clock.hold(progress)
        } else {
            clock.play(from: progress >= 1 ? 0 : progress)
        }
    }

    private func restart() {
        clock = RevealClock()
        clock.play(from: 0)
    }
}

/// The stage's own clock for Playing: it runs from where it was held, at the motion policy's
/// speed, so the slider can follow and scrub the print.
private struct RevealClock: Equatable {
    private var started: Date?
    private var from = 0.0

    var isPlaying: Bool { started != nil }

    /// Where the print is at `date`, when it takes `total` seconds from start to rest.
    func progress(at date: Date, total: Double) -> Double {
        guard let started else { return from }
        guard total > 0 else { return 1 }
        return min(1, from + date.timeIntervalSince(started) / total)
    }

    /// Seconds left to rest while playing, when it takes `total` seconds from start to rest.
    func remaining(total: Double) -> Double? {
        started.map { max(0, (1 - from) * total - Date.now.timeIntervalSince($0)) }
    }

    mutating func play(from progress: Double) {
        from = progress
        started = .now
    }

    mutating func hold(_ progress: Double) {
        from = min(max(progress, 0), 1)
        started = nil
    }
}
