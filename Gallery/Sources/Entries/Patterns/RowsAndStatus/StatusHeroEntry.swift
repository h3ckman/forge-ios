// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension RowsAndStatusPatternEntries {
    static let statusHero = GalleryEntry(
        id: "kit.status-hero", name: "Status Hero",
        summary: "The big live card at the top of a page: state, a big value, time left, metrics and actions.",
        group: .statusAndData, layer: .pattern, status: .needsReview,
        variants: [Variant("ring", "Ring"), Variant("bar", "Bar"), Variant("compact", "Compact"),
                   Variant("tour", "State Tour", note: "Moves through every state every few seconds, with each state's symbol motion and haptic."),
                   Variant("every-state", "Every State")],
        states: [.full, .loading, .disabled],
        controls: [.textLength,
                   .choice("state", "Printer state", PrinterStateBadge.State.allCases.map(\.rawValue), initial: "printing"),
                   .toggle("live", "Live values", true), .toggle("metrics", "Metric chips", true),
                   .toggle("actions", "Actions", true)],
        rules: [9, 21, 23, 24, 32, 33, 35, 38, 39, 42, 44],
        builtFrom: ["StatusHero", "ProgressRing", "ProgressView(value:)", ".progressViewStyle(.ring())", "PrinterStateBadge", "PrinterStateSymbol", "MetricChip", "MetricStrip",
                    ".contentTransition(.numericText(value:))", ".sensoryFeedback(trigger:)", "ProgressView(value:)",
                    "Gauge", ".gaugeStyle(.accessoryCircularCapacity)", ".tint(Gradient(colors:))", "GroupBox", "CardGroupBoxStyle: GroupBoxStyle", ".backgroundStyle(_:)", ".actionButton(_:)", "ViewThatFits", ".confirmationDialog"],
        usedIn: ["Printer tab (the pilot in Phase 1)", "A print's page", "Printers list (Compact)"],
        whenToUse: "The top of a page about one live thing, a printer or a print: what it's doing, how far along, what it needs from you. Compact for a sticky bar under the title while the page scrolls, or a list of printers.",
        whenNotToUse: "Anything that isn't live, or a page about many things: use rows with a status badge. Never two heroes on one page. Not for the tab bar's accessory, which has its own status capsule.",
        motion: "Values and time left roll in place (numericText, slow duration token), the ring fills smoothly, and the state's symbol speaks the symbol language: heating's flame glows, pulsing, printing breathes, paused replaces the printer, done draws its check on with a success haptic, an error wiggles once with an error haptic. Changing state cross-fades the hero's words and actions. With Reduce Motion the values and symbol change at once with a fade, and the haptics still play.",
        snippet: """
        StatusHero(state: .printing, title: Text(job.name),
                   subtitle: Text("Ender 3 Pro · Layer \\(layer) of \\(layers)"),
                   progress: job.progress, timeLeft: Text("1 hr, 12 min left")) {
            MetricChip(Text("Nozzle"), value: Text(nozzle, format: .number), unit: Text("°C"),
                       systemImage: "flame.fill", tint: Color(Tokens.Color.Printer.heating), rolling: nozzle)
        } actions: {
            Button("Pause", systemImage: "pause.fill") { … }.actionButton(.primary)
            Button("Cancel", systemImage: "xmark") { … }.actionButton(.secondary)
        }
        """,
        stage: .inline(minHeight: 460),
        added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        StatusHeroStage(context: context)
    }
}

private struct StatusHeroStage: View {
    let context: EntryContext
    @State private var print: PrintSimulation
    @State private var tourStop = 0
    @State private var tourTicks = 0

    init(context: EntryContext) {
        self.context = context
        _print = State(initialValue: .sample(Self.startingState(context)))
    }

    /// The tour's stops and how long each is held, in ticks.
    private static let tour: [(PrinterStateBadge.State, Int)] = [
        (.idle, 3), (.heating, 6), (.printing, 6), (.paused, 3), (.printing, 4), (.done, 5), (.error, 4), (.offline, 3),
    ]

    private var chosenState: PrinterStateBadge.State {
        if context.isOffline { return .offline }
        return PrinterStateBadge.State(rawValue: context.choice("state")) ?? .printing
    }

    private static func startingState(_ context: EntryContext) -> PrinterStateBadge.State {
        if context.variant == "tour" { return tour[0].0 }
        if context.isOffline { return .offline }
        return PrinterStateBadge.State(rawValue: context.choice("state")) ?? .printing
    }

    var body: some View {
        Group {
            switch context.variant {
            case "every-state":
                VStack(spacing: Tokens.Spacing.m) {
                    ForEach(PrinterStateBadge.State.allCases, id: \.self) { state in
                        StatusHeroSample(context: context, print: .sample(state), style: .compact, onChange: { _ in })
                    }
                }
            default:
                StatusHeroSample(context: context, print: print, style: style) { newState in
                    print = .sample(newState)
                }
            }
        }
        .frame(maxWidth: 620)
        .redacted(reason: context.state == .loading ? .placeholder : [])
        .disabled(context.state == .disabled)
        .onChange(of: chosenState) { reset() }
        .onChange(of: context.variant) { reset() }
        .rowsAndStatusTicker(context.flag("live") && context.state == .full && context.variant != "every-state",
                             id: "\(context.variant)-\(chosenState)") {
            step()
        }
        .accessibilityIdentifier(context.id("hero"))
    }

    private var style: StatusHeroLayout {
        switch context.variant {
        case "bar": .bar
        case "compact": .compact
        default: .ring
        }
    }

    private func reset() {
        tourStop = 0
        tourTicks = 0
        print = .sample(Self.startingState(context))
    }

    private func step() {
        guard context.variant == "tour" else {
            print.tick()
            return
        }
        tourTicks += 1
        let (_, hold) = Self.tour[tourStop]
        if tourTicks >= hold {
            tourTicks = 0
            tourStop = (tourStop + 1) % Self.tour.count
            let next = Self.tour[tourStop].0
            // Arriving in printing from heating keeps the warm heaters, so the tour reads as one print.
            var arriving = PrintSimulation.sample(next)
            if next == .printing, print.state == .paused { arriving.progress = print.progress }
            print = arriving
        } else {
            print.tick()
        }
    }
}

/// The hero for one sample print, with its words, metrics and actions for its state.
struct StatusHeroSample: View {
    let context: EntryContext
    let print: PrintSimulation
    let style: StatusHeroLayout
    /// Asks the stage to move the print to another state (Pause, Resume, Cancel…).
    let onChange: (PrinterStateBadge.State) -> Void
    /// Plays the state's haptic when it changes.
    var haptics = true
    @State private var confirmsCancel = false

    init(context: EntryContext, print: PrintSimulation, style: StatusHeroLayout,
         onChange: @escaping (PrinterStateBadge.State) -> Void, haptics: Bool = true) {
        self.context = context
        self.print = print
        self.style = style
        self.onChange = onChange
        self.haptics = haptics
    }

    private var printer: Samples.Printer { Samples.printers[0] }
    private var model: Samples.Model { Samples.models[1] }

    var body: some View {
        StatusHero(state: print.state, title: title, subtitle: subtitle, stateLabel: stateLabel, value: value.text,
                   rolling: value.number, progress: progress, progressTint: progressTint, timeLeft: timeLeft,
                   message: message, style: style, haptics: haptics) {
            metrics
        } actions: {
            actions
        }
    }

    // MARK: Words

    private var title: Text {
        switch print.state {
        case .idle, .offline: Text(context.text(printer.name, long: "\(printer.name) in the workshop"))
        default: Text(context.text(model.name, long: "\(model.name), PETG, 0.2 mm layers"))
        }
    }

    private var subtitle: Text? {
        let layer = context.number(Double(print.layer))
        let layers = context.number(Double(print.layers))
        switch print.state {
        case .heating:
            return Text(context.text("\(printer.name) · heating to \(context.temperature(print.nozzleTarget))"))
        case .printing: return Text(context.text("\(printer.name) · Layer \(layer) of \(layers)"))
        case .paused: return Text(context.text("\(printer.name) · Paused at layer \(layer) of \(layers)"))
        case .done: return Text(context.text("\(printer.name) · 1 hr, 52 min · 31 g PETG"))
        case .error: return Text(context.text("\(printer.name) · Stopped at layer \(layer) of \(layers)"))
        case .idle: return Text(context.text("\(printer.model) · \(printer.connector)"))
        case .offline: return Text(context.text("\(printer.model) · \(printer.connector)"))
        }
    }

    private var stateLabel: Text? {
        print.state == .heating && print.isWarm ? Text(context.text("Starting")) : nil
    }

    private var value: (text: Text?, number: Double?) {
        guard print.state == .heating else { return (nil, nil) }
        let degrees = RowsAndStatusFormat.degrees(print.nozzle, context)
        return (Text(verbatim: "\(degrees.digits)°"), degrees.number)
    }

    private var progress: Double? {
        switch print.state {
        case .heating: print.heatFraction
        case .printing, .paused, .done, .error: print.progress
        case .idle, .offline: nil
        }
    }

    private var progressTint: Color? {
        print.state == .heating ? HeatScale.color(at: print.heatFraction) : nil
    }

    private var timeLeft: Text? {
        switch print.state {
        case .heating:
            return Text(context.text("About \(RowsAndStatusFormat.duration(seconds: max(60, Int((1 - print.heatFraction) * 300)), context)) to go"))
        case .printing, .paused:
            return Text(context.text("\(RowsAndStatusFormat.duration(seconds: print.secondsLeft, context)) left"))
        case .done:
            return Text(context.text("Finished at \(context.conditions.time(hour: 14, minute: 20))"))
        case .error, .idle, .offline:
            return nil
        }
    }

    private var message: Text? {
        switch print.state {
        case .error:
            Text(context.text("Thermal runaway on the nozzle. The heaters are off.",
                              long: "Thermal runaway on the nozzle: it stopped heating while printing. The heaters are off and the print can't continue."))
        case .offline:
            Text(context.text("Last seen 12 min ago. Check that it's on and on the same network."))
        default: nil
        }
    }

    // MARK: Metrics

    @ViewBuilder private var metrics: some View {
        if context.flag("metrics") {
            switch print.state {
            case .done:
                MetricChip(Text(context.text("Time")), value: Text(RowsAndStatusFormat.duration(seconds: 6_720, context)),
                           systemImage: "clock", tint: Color(Tokens.Color.Job.done))
                MetricChip(Text(context.text("Filament")), value: Text(verbatim: context.number(31)), unit: Text(verbatim: "g"),
                           systemImage: "scalemass", tint: Color(Tokens.Color.Data.all[2]))
                MetricChip(Text(context.text("Layers")), value: Text(verbatim: context.number(Double(print.layers))),
                           systemImage: "square.stack.3d.up", tint: Color(Tokens.Color.Data.all[0]))
                temperature(context.text("Nozzle"), print.nozzle, target: nil, systemImage: "flame")
            default:
                temperature(context.text("Nozzle"), print.nozzle, target: print.nozzleTarget, systemImage: "flame.fill")
                temperature(context.text("Bed"), print.bed, target: print.bedTarget, systemImage: "square.stack.fill")
                if [.printing, .paused].contains(print.state) {
                    MetricChip(Text(context.text("Fan")), value: Text(RowsAndStatusFormat.percent(print.fan, context)),
                               systemImage: "fan.fill", tint: Color(Tokens.Color.Data.all[1]), rolling: print.fan, dial: {
                        Gauge(value: print.fan) { Text(context.text("Fan")) } currentValueLabel: {
                            Text(RowsAndStatusFormat.percent(print.fan, context))
                        }
                        .tint(Color(Tokens.Color.Data.all[1]))
                    })
                    MetricChip(Text(context.text("Speed")), value: Text(verbatim: context.number(print.speed)),
                               unit: Text(verbatim: "mm/s"), systemImage: "gauge.with.dots.needle.67percent",
                               tint: Color(Tokens.Color.Data.all[0]),
                               trend: print.speed > 180 ? MetricTrend(.up, Text(context.text("Fast walls"))) :
                                   MetricTrend(.steady, Text(context.text("Steady"))),
                               rolling: print.speed)
                }
            }
        }
    }

    private func temperature(_ label: String, _ celsius: Double, target: Double?, systemImage: String) -> some View {
        let offline = print.state == .offline
        let degrees = RowsAndStatusFormat.degrees(celsius, context)
        let fraction = (target ?? 0) > 0 ? min(celsius / (target ?? 1), 1) : min(celsius / 300, 1)
        return MetricChip(Text(label), value: Text(verbatim: offline ? "—" : degrees.digits), unit: Text(verbatim: degrees.unit),
                          systemImage: systemImage, tint: offline ? .secondary : HeatScale.color(at: fraction),
                          rolling: degrees.number, gauge: {
            if !offline {
                Gauge(value: fraction) { Text(label) }
                    .tint(Gradient(colors: HeatScale.colors))
            }
        })
    }

    // MARK: Actions

    @ViewBuilder private var actions: some View {
        if context.flag("actions") {
            switch print.state {
            case .heating:
                Button(context.text("Cool Down"), systemImage: "snowflake") { onChange(.idle) }.actionButton(.secondary)
            case .printing:
                Button(context.text("Pause"), systemImage: "pause.fill") { onChange(.paused) }.actionButton(.primary)
                cancel
            case .paused:
                Button(context.text("Resume"), systemImage: "play.fill") { onChange(.printing) }.actionButton(.primary)
                cancel
            case .done:
                Button(context.text("Print Again"), systemImage: "arrow.clockwise") { onChange(.heating) }.actionButton(.primary)
                Button(context.text("Details"), systemImage: "info.circle") {}.actionButton(.secondary)
            case .error:
                Button(context.text("Restart Printer"), systemImage: "power") { onChange(.idle) }.actionButton(.primary)
                Button(context.text("View Log"), systemImage: "doc.text.magnifyingglass") {}.actionButton(.secondary)
            case .idle:
                Button(context.text("Print…"), systemImage: "printer.fill") { onChange(.heating) }.actionButton(.primary)
                Button(context.text("Preheat"), systemImage: "flame") { onChange(.heating) }.actionButton(.secondary)
            case .offline:
                Button(context.text("Retry"), systemImage: "arrow.clockwise") { onChange(.idle) }.actionButton(.primary)
            }
        }
    }

    private var cancel: some View {
        Button(context.text("Cancel"), systemImage: "xmark") { confirmsCancel = true }
            .actionButton(.secondary)
            .confirmationDialog(Text(context.text("Cancel this print?")), isPresented: $confirmsCancel, titleVisibility: .visible) {
                Button(context.text("Cancel Print"), role: .destructive) { onChange(.idle) }
                Button(context.text("Keep Printing"), role: .cancel) {}
            } message: {
                Text(context.text("The part stays on the bed. You can't resume a canceled print."))
            }
    }
}
