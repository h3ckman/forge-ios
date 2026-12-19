// SPDX-License-Identifier: AGPL-3.0-only
import AppIntents
import ForgeUI
import SwiftUI

extension CreateAndSystemScenes {
    static let askSiri = GalleryEntry(
        id: "scene.ask-siri", name: "Ask Siri",
        summary: "Our Siri cards in the order a conversation shows them: status, pause, find, make and why it failed.",
        group: .glance, layer: .scene, status: .needsReview,
        rules: [28, 21, 32, 35, 36, 39, 41, 42, 43, 44],
        builtFrom: ["PrintStatusSnippet", "ConfirmationSnippet", "SearchResultsSnippet", "MakePartSnippet", "FailureSnippet",
                    "SnippetMessage", "BuildPlate (the part's preview)", "PrintFeed (the camera still)", "LivePrint",
                    "ScrollView", ".defaultScrollAnchor(.bottom, for: .sizeChanges)", ".safeAreaBar(edge: .bottom)",
                    ".accessibilityAction(named:)", "Button(intent:)", "AppIntent"],
        usedIn: ["Siri", "Shortcuts", "Spotlight's App Shortcuts"],
        whenToUse: "To judge the Siri cards together, as one person's conversation: each answer follows the question before it, the pause asks first and then shows the paused print, and the failure is explained in steps.",
        whenNotToUse: "Not a picture of Siri: the cards sit on a plain stage, and Siri's own platter, transcript and buttons are never drawn. The buttons under the confirmation only stand in for Siri's.",
        motion: "Each answer rises in under its question and the stage scrolls to it; numbers in the status card roll as the print runs. With Reduce Motion answers fade in and the print holds still.",
        snippet: """
        PrintStatusSnippet(status) { CameraStill() }       // "How's my print?"
        ConfirmationSnippet(title: Text("Pause the print?"), …)  // "Pause it", then the paused status
        SearchResultsSnippet(query: "spool holder", results: results)
        MakePartSnippet(name: Text("Wall hook"), …) {
            Button(intent: OpenPartOnPlateIntent()) { Label("Open on the Plate", systemImage: "square.on.square.dashed") }
        } preview: { preview }
        FailureSnippet(printer: Text(printer.name), cause: …, steps: steps) {}
        """,
        stage: .screen, backdrop: .plain, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        AskSiriScene(context: context)
    }
}

/// Open on the Plate from the made part's snippet. A snippet's buttons run App Intents, as a
/// widget's do; in the Gallery it does nothing.
struct OpenPartOnPlateIntent: AppIntent {
    static let title: LocalizedStringResource = "Open on the Plate"
    static let isDiscoverable = false

    func perform() async throws -> some IntentResult { .result() }
}

/// One person's conversation with Siri about their printers, a question at a time.
private struct AskSiriScene: View {
    let context: EntryContext
    @Environment(\.isGallerySnapshot) private var isSnapshot
    @Environment(\.isGalleryThumbnail) private var isThumbnail
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.forgeMotion) private var motion
    @State private var asked = 1
    @State private var pause: PauseAnswer?

    /// A turn's width: a snippet's, as `SiriStage` holds it, with its question over it.
    private static let turnWidth: CGFloat = 420

    /// What the person said to "Pause it": the print as it was when it paused, or no.
    enum PauseAnswer: Equatable {
        case paused(LivePrint)
        case declined
    }

    enum Turn: Int, CaseIterable, Identifiable {
        case status = 1, pause, find, make, why
        var id: Int { rawValue }

        /// What the person says, with the hook's length in Tune's unit, like the card that answers.
        func question(_ context: EntryContext) -> String {
            switch self {
            case .status: "How's my print?"
            case .pause: "Pause it"
            case .find: "Find a spool holder"
            case .make: "Make a \(context.length(40, fractionDigits: 0)) hook"
            case .why: "Why did it fail?"
            }
        }
    }

    /// Snapshots and cards show the whole conversation, with the pause confirmed.
    private var showsAll: Bool { isSnapshot || isThumbnail }
    private var turns: [Turn] { Array(Turn.allCases.prefix(showsAll ? Turn.allCases.count : asked)) }
    private var answer: PauseAnswer? { showsAll ? .paused(LivePrint(elapsed: 0)) : pause }
    private var next: Turn? { showsAll ? nil : Turn(rawValue: asked + 1) }
    /// The next question waits while Siri waits for an answer to "Pause it".
    private var waitsForAnswer: Bool { asked == Turn.pause.rawValue && answer == nil }

    var body: some View {
        NavigationStack {
            ScrollView {
                livePrint { print in
                    conversation(print)
                }
                .padding(Tokens.Spacing.l)
            }
            .defaultScrollAnchor(.bottom, for: .sizeChanges)
            .contentMargins(.bottom, Tokens.Spacing.xl, for: .scrollContent)
            .navigationTitle(Text(verbatim: "Ask Siri"))
            .navigationSubtitle(Text(context.text("Question \(turns.count) of \(Turn.allCases.count)")))
            .safeAreaBar(edge: .bottom) { controls }
        }
        .accessibilityAction(named: Text(context.text("Ask the Next Question"))) { ask() }
        .accessibilityIdentifier(context.id("conversation"))
    }

    // MARK: The conversation

    private var columns: [GridItem] {
        if sizeClass == .regular, !typeSize.isAccessibilitySize {
            return [GridItem(.adaptive(minimum: Self.turnWidth * 0.9), spacing: Tokens.Spacing.xl, alignment: .top)]
        }
        return [GridItem(.flexible())]
    }

    private func conversation(_ print: LivePrint) -> some View {
        LazyVGrid(columns: columns, alignment: .center, spacing: Tokens.Spacing.xxl) {
            ForEach(turns) { turn in
                VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
                    question(turn)
                    answer(turn, print: print)
                }
                .frame(maxWidth: Self.turnWidth)
                .transition(motion.reduced ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier(context.id("turn-\(turn.rawValue)"))
            }
        }
        .paced(.forge(duration: Tokens.Motion.Duration.slow), value: asked)
        .paced(.forge(duration: Tokens.Motion.Duration.slow), value: pause)
    }

    /// What the person said, quoted, with a waveform for a voice: the stage's own words, not
    /// Siri's transcript.
    private func question(_ turn: Turn) -> some View {
        Label {
            Text(verbatim: "“\(context.text(turn.question(context)))”")
        } icon: {
            Image(systemName: "waveform")
        }
        .textRole(.header)
        .font(.headline)
        .foregroundStyle(.secondary)
        .accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder private func answer(_ turn: Turn, print: LivePrint) -> some View {
        switch turn {
        case .status:
            SiriStage(context: context) {
                PrintStatusSnippet(status(pausedPrint ?? print, paused: pausedPrint != nil)) {
                    SampleStill()
                }
            }
        case .pause:
            SiriStage(context: context) { confirmation }
            switch answer {
            case .paused(let at)?:
                SiriStage(context: context) {
                    PrintStatusSnippet(status(at, paused: true))
                }
                .transition(.opacity)
            case .declined?:
                SiriStage(context: context) {
                    SnippetMessage(title: Text(context.text("Okay, I won't")),
                                   message: Text(context.text("\(printer.name) keeps printing.")), systemImage: "hand.raised.fill")
                }
                .transition(.opacity)
            case nil:
                SiriAnswerBar(context: context, confirm: "Pause", isDestructive: false,
                              onConfirm: { pause = .paused(print) }, onCancel: { pause = .declined })
                    .frame(maxWidth: .infinity)
            }
        case .find:
            SiriStage(context: context) {
                SearchResultsSnippet(query: context.text("spool holder"), results: SiriSamples.results(context))
            }
        case .make:
            SiriStage(context: context) { makePart }
        case .why:
            SiriStage(context: context) { failure }
        }
    }

    private var pausedPrint: LivePrint? {
        if case .paused(let at)? = answer { return at }
        return nil
    }

    // MARK: The cards

    private var printer: Samples.Printer { Samples.printers[0] }

    private func status(_ print: LivePrint, paused: Bool) -> PrintStatus {
        let touch = Samples.touch(for: printer)
        let left = Duration.seconds(print.minutesLeft * 60).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))
        let headline = if paused { context.text("Paused at layer \(print.layer)") }
                       else if print.isDone { context.text("Finished just now") }
                       else { context.text("\(left) left") }
        return PrintStatus(printer: Text(context.text(printer.name, long: "\(printer.name) in the workshop")),
                           color: touch.color, symbol: touch.symbol,
                           state: paused ? .paused : (print.isDone ? .done : .printing),
                           job: Text(context.text("Temperature tower", long: "Temperature tower, PETG, 0.2 mm layers")),
                           progress: print.progress, headline: Text(headline),
                           detail: Text(context.text("Layer \(print.layer) of \(LivePrint.totalLayers)")),
                           nozzle: Text(context.temperature(print.nozzle.rounded())), bed: Text(context.temperature(print.bed.rounded())),
                           nozzleHeat: min(1, print.nozzle / 270), bedHeat: min(1, print.bed / 150))
    }

    private var confirmation: ConfirmationSnippet {
        ConfirmationSnippet(title: Text(context.text("Pause the print?")),
                            message: Text(context.text("Temperature tower pauses after the current layer; the head parks at the back.")),
                            systemImage: "pause.circle.fill", printer: Text(context.text(printer.name)),
                            color: Samples.touch(for: printer).color,
                            consequences: [Text(context.text("The nozzle stays at \(context.temperature(215))"))])
    }

    private var makePart: some View {
        MakePartSnippet(
            name: Text(context.text("Wall hook", long: "Wall hook for a 2 kg spool")),
            size: Text(verbatim: "\(context.length(40, fractionDigits: 0)) × \(context.length(18, fractionDigits: 0)) × \(context.length(52, fractionDigits: 0))"),
            settings: [(Text(context.text("Load")), Text(context.text("2 kg"))),
                       (Text(context.text("Screw")), Text(context.text("M4 countersunk"))),
                       (Text(context.text("Material")), Text(verbatim: "PETG"))],
            action: {
                Button(intent: OpenPartOnPlateIntent()) {
                    Label { Text(context.text("Open on the Plate")) } icon: { Image(systemName: "square.on.square.dashed") }
                }
            }
        ) {
            BuildPlate(parts: [PlatePart(id: "hook", shape: .box(width: 40, depth: 18, height: 52), center: CGPoint(x: 110, y: 110),
                                         rotation: 24, color: Color(Tokens.GCode.Tool.tool1))])
                .frame(height: Tokens.Size.thumbnail * 3)
                .clipShape(.rect(cornerRadius: Tokens.Radius.m))
                .accessibilityLabel(Text(context.text("Preview of the hook on the plate")))
        }
    }

    private var failure: some View {
        let voron = Samples.printers[1]
        return FailureSnippet(
            printer: Text(context.text(voron.name)), color: Samples.touch(for: voron).color,
            cause: Text(context.text("The nozzle heater stopped keeping up",
                                     long: "The nozzle heater stopped keeping up and the printer shut down to stay safe")),
            logLine: "!! Heater extruder not heating at expected rate",
            steps: [Text(context.text("Check the heater cartridge's wires at the hot end")),
                    Text(context.text("Fit the silicone sock back over the block")),
                    Text(context.text("Run a PID tune before printing again"))]
        ) {}
    }

    // MARK: Stepping through

    private var controls: some View {
        HStack {
            Spacer(minLength: 0)
            if let next {
                Button { ask() } label: {
                    Label {
                        Text(verbatim: "“\(context.text(next.question(context)))”")
                    } icon: {
                        Image(systemName: "waveform")
                    }
                }
                .actionButton(.primary)
                .disabled(waitsForAnswer)
                .accessibilityLabel(Text(context.text("Ask “\(next.question(context))”")))
                .accessibilityIdentifier(context.id("next"))
            } else if !showsAll {
                Button(context.text("Start Over"), systemImage: "arrow.counterclockwise") {
                    asked = 1
                    pause = nil
                }
                .buttonStyle(.glass)
                .accessibilityIdentifier(context.id("start-over"))
            }
        }
        .padding(.horizontal, Tokens.Spacing.l)
        .padding(.bottom, Tokens.Spacing.s)
    }

    private func ask() {
        guard let next, !waitsForAnswer else { return }
        asked = next.rawValue
    }
}
