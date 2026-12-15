// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension RowsAndStatusPatternEntries {
    static let stateChanges = GalleryEntry(
        id: "kit.state-changes", name: "State Changes",
        summary: "The symbol language's effects with matching haptics: heating rises, printing breathes, paused replaces, done draws on, an error wiggles once.",
        group: .statusAndData, layer: .pattern, status: .needsReview,
        variants: [Variant("journey", "A Print's Journey",
                           note: "Plays a print from ready to finished, then an error and a lost connection, with each arrival's haptic."),
                   Variant("every-state", "Every State", note: "Tap a state to play its arrival again."),
                   Variant("together", "Badge, Row and Hero", note: "One state change reaching every view that shows it; only the hero plays the haptic."),
                   Variant("compare", "Reduce Motion Side by Side"),
                   Variant("haptics", "Haptics")],
        states: [.full],
        controls: [.toggle("auto", "Play by itself", true), .toggle("haptics", "Haptics", true)],
        rules: [32, 36, 38, 39, 40, 42],
        builtFrom: ["PrinterStateSymbol", "PrinterStateBadge", "StatusRow", "StatusHero", ".symbolEffect(.breathe)",
                    ".symbolEffect(.wiggle)", ".contentTransition(.symbolEffect(.replace.magic(fallback:)))",
                    ".transition(.symbolEffect(.drawOn))", ".phaseAnimator", ".sensoryFeedback(trigger:)",
                    "PrinterStateBadge.State.arrivalFeedback", ".printerStateFeedback(_:)"],
        usedIn: ["Printer tab", "Printers list", "The print accessory", "Live Activity", "Widgets"],
        whenToUse: "Wherever a printer's state shows. Each meaning has one symbol and one behavior, everywhere: idle is still, heating's flame fills from the base up, printing's printer breathes, paused replaces it with pause, a finished print draws its check on, and an error wiggles once when it arrives.",
        whenNotToUse: "Results that aren't a printer's state (a slice finished, a sync failed): a label in the status colors. Never a continuous effect on more than one thing the person isn't watching; never a haptic from every row of a list.",
        motion: "Symbol effects at our motion speed: replace with a magic morph, Draw On for the check, a single wiggle for an error, breathe and the rising fill on repeat while the state lasts. Haptics: success for finished, error for an error, a firm tap for paused, a soft tap for heating and printing, nothing for ready or a lost connection. With Reduce Motion the symbol cross-fades and nothing repeats; the haptics still play.",
        snippet: """
        PrinterStateSymbol(printer.state, haptics: true)
            .font(.largeTitle)
        PrinterStateBadge(printer.state)        // the same motion, no haptic
        content.printerStateFeedback(printer.state)  // the haptic alone
        """,
        stage: .inline(minHeight: 420),
        added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        StateChangesStage(context: context)
    }
}

private typealias PrinterState = PrinterStateBadge.State

/// What each state's arrival does, in words, for the stage's captions.
private extension PrinterStateBadge.State {
    var motionWords: String {
        switch self {
        case .offline: "Still. No haptic: nothing happened to the print."
        case .idle: "Still. No haptic."
        case .heating: "The flame fills from the base up, again and again. Soft tap."
        case .printing: "The printer breathes. Soft tap."
        case .paused: "The printer is replaced by pause. Firm tap."
        case .done: "The check draws on. Success haptic."
        case .error: "The triangle wiggles once. Error haptic."
        }
    }

    /// Where a replay of this state's arrival starts from.
    var replayFrom: PrinterStateBadge.State {
        switch self {
        case .heating, .offline: .idle
        case .printing: .heating
        case .paused, .done, .error: .printing
        case .idle: .done
        }
    }
}

private struct StateChangesStage: View {
    let context: EntryContext
    @State private var stop = 0
    @State private var held = 0

    /// The journey's stops and how many ticks each is held.
    private static let journey: [(PrinterState, Int)] = [
        (.idle, 2), (.heating, 5), (.printing, 4), (.paused, 3), (.printing, 3), (.done, 4), (.idle, 2), (.printing, 3),
        (.error, 4), (.offline, 3),
    ]

    private var state: PrinterState { Self.journey[stop].0 }

    var body: some View {
        Group {
            switch context.variant {
            case "every-state": EveryState(context: context)
            case "together": Together(context: context, state: state, step: advance)
            case "compare":
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: Tokens.Spacing.l) { compareSides }
                    VStack(spacing: Tokens.Spacing.l) { compareSides }
                }
            case "haptics": HapticsList(context: context)
            default: Journey(context: context, state: state, haptics: context.flag("haptics"), step: advance) { index in
                stop = index
                held = 0
            }
            }
        }
        .frame(maxWidth: 640)
        .onChange(of: context.variant) { stop = 0; held = 0 }
        .rowsAndStatusTicker(context.flag("auto") && ["journey", "together", "compare"].contains(context.variant),
                             id: context.variant) {
            held += 1
            if held >= Self.journey[stop].1 { advance() }
        }
        .accessibilityIdentifier(context.id("states"))
    }

    @ViewBuilder private var compareSides: some View {
        StateCard(context: context, title: "Motion", state: state, haptics: context.flag("haptics"))
        StateCard(context: context, title: "Reduce Motion", state: state, haptics: false)
            .modifier(ReducedMotion())
    }

    private func advance() {
        held = 0
        stop = (stop + 1) % Self.journey.count
    }

    static var journeyStates: [PrinterState] { journey.map(\.0) }
}

/// The Reduce Motion version of everything inside, at the Gallery's speed.
private struct ReducedMotion: ViewModifier {
    @Environment(\.forgeMotion) private var motion

    func body(content: Content) -> some View {
        content.environment(\.forgeMotion, MotionPolicy(speed: motion.speed, reduced: true))
    }
}

// MARK: - A print's journey

private struct Journey: View {
    let context: EntryContext
    let state: PrinterState
    let haptics: Bool
    let step: () -> Void
    let jump: (Int) -> Void

    var body: some View {
        VStack(spacing: Tokens.Spacing.xl) {
            StateCard(context: context, title: nil, state: state, haptics: haptics)
            ScrollView(.horizontal) {
                HStack(spacing: Tokens.Spacing.s) {
                    ForEach(Array(PrinterState.allCases.enumerated()), id: \.element) { _, candidate in
                        Button {
                            if let index = StateChangesStage.journeyStates.firstIndex(of: candidate) { jump(index) }
                        } label: {
                            Label { Text(candidate.title) } icon: { Image(systemName: candidate.systemImage) }
                        }
                        .buttonStyle(.bordered)
                        .tint(candidate == state ? Color(candidate.color) : nil)
                        .controlSize(.small)
                        .accessibilityAddTraits(candidate == state ? .isSelected : [])
                    }
                }
            }
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
            Button(context.text("Next State"), systemImage: "forward.fill", action: step).actionButton(.secondary)
        }
    }
}

/// One state, large: its symbol, its badge, and what its arrival does.
private struct StateCard: View {
    let context: EntryContext
    let title: String?
    let state: PrinterState
    let haptics: Bool
    @ScaledMetric(relativeTo: .largeTitle) private var symbolSize = Tokens.Spacing.xxxl * 1.5

    var body: some View {
        VStack(spacing: Tokens.Spacing.m) {
            if let title {
                Text(context.text(title)).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            PrinterStateSymbol(state, haptics: haptics)
                .font(.system(size: symbolSize))
                .frame(height: symbolSize * 1.3)
            PrinterStateBadge(state)
            Text(context.text(state.motionWords))
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .contentTransition(.interpolate)
                .frame(maxWidth: .infinity)
        }
        .padding(Tokens.Spacing.xl)
        .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Every state

private struct EveryState: View {
    let context: EntryContext
    @State private var shown: [PrinterState: PrinterState] = [:]
    @State private var replaying: PrinterState?
    @ScaledMetric(relativeTo: .body) private var tile = Tokens.Size.thumbnail * 2.5
    @Environment(\.forgeMotion) private var motion

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: tile), spacing: Tokens.Spacing.m)], spacing: Tokens.Spacing.m) {
            ForEach(PrinterState.allCases, id: \.self) { state in
                Button { replay(state) } label: {
                    VStack(spacing: Tokens.Spacing.s) {
                        PrinterStateSymbol(shown[state] ?? state, haptics: context.flag("haptics") && replaying == state)
                            .font(.largeTitle)
                            .frame(height: Tokens.Size.hitTarget)
                        Text(state.title).font(.subheadline.weight(.semibold))
                        Text(context.text(state.motionWords)).font(.caption2).foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .lineLimit(3, reservesSpace: true)
                    }
                    .padding(Tokens.Spacing.m)
                    .frame(maxWidth: .infinity)
                    .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.l))
                    .contentShape(.rect(cornerRadius: Tokens.Radius.l))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(state.title))
                .accessibilityHint(Text(context.text("Plays its arrival again")))
                .accessibilityIdentifier(context.id(state.rawValue))
            }
        }
    }

    /// Steps back to the state before, then arrives again, so the arrival's own effect plays.
    private func replay(_ state: PrinterState) {
        replaying = nil
        shown[state] = state.replayFrom
        Task {
            try? await Task.sleep(for: .seconds(motion.duration(Tokens.Motion.Duration.slow * 2)))
            replaying = state
            shown[state] = state
        }
    }
}

// MARK: - Badge, row and hero together

private struct Together: View {
    let context: EntryContext
    let state: PrinterState
    let step: () -> Void

    private var print: PrintSimulation { .sample(state) }

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
            StatusHeroSample(context: context, print: print, style: .compact, onChange: { _ in }, haptics: context.flag("haptics"))
            StatusRow(Text(context.text(Samples.printers[0].name)), detail: Text(context.text(Samples.printers[0].model)), state: state,
                      stateDetail: state == .printing ? Text(RowsAndStatusFormat.percent(print.progress, context)) : nil,
                      rolling: print.progress) {
                IconTile(systemImage: Samples.printers[0].systemImage, color: Samples.printers[0].color)
            }
            .padding(Tokens.Spacing.m)
            .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.l))
            HStack {
                PrinterStateBadge(state)
                Spacer()
                Button(context.text("Next State"), systemImage: "forward.fill", action: step).actionButton(.secondary)
            }
        }
    }
}

// MARK: - Haptics

private struct HapticsList: View {
    let context: EntryContext
    @State private var plays: [PrinterState: Int] = [:]

    var body: some View {
        VStack(spacing: 0) {
            ForEach(PrinterState.allCases, id: \.self) { state in
                HStack(spacing: Tokens.Spacing.m) {
                    PrinterStateSymbol(state).font(.title3).frame(width: Tokens.Size.hitTarget)
                    VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                        Text(state.title).font(.body.weight(.semibold))
                        Text(context.text(feedbackName(state))).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: Tokens.Spacing.s)
                    Button(context.text("Play"), systemImage: "play.fill") { plays[state, default: 0] += 1 }
                        .labelStyle(.iconOnly)
                        .actionButton(.secondary)
                        .disabled(state.arrivalFeedback == nil)
                        .accessibilityLabel(Text(context.text("Play the \(state.title) haptic")))
                        .sensoryFeedback(trigger: plays[state, default: 0]) { _, _ in context.flag("haptics") ? state.arrivalFeedback : nil }
                }
                .padding(.vertical, Tokens.Spacing.s)
                if state != PrinterState.allCases.last { Divider() }
            }
        }
        .padding(.horizontal, Tokens.Spacing.l)
        .padding(.vertical, Tokens.Spacing.s)
        .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
    }

    private func feedbackName(_ state: PrinterState) -> String {
        switch state {
        case .done: ".success"
        case .error: ".error"
        case .paused: ".impact(weight: .medium)"
        case .heating, .printing: ".impact(flexibility: .soft, intensity: 0.6)"
        case .idle, .offline: "None"
        }
    }
}
