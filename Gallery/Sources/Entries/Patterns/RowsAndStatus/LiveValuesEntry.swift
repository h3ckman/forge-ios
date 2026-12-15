// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension RowsAndStatusPatternEntries {
    static let liveValues = GalleryEntry(
        id: "kit.live-values", name: "Live Values",
        summary: "Temperatures, times and progress that roll in place, and rings and gauges that fill smoothly.",
        group: .statusAndData, layer: .pattern, status: .needsReview,
        variants: [Variant("heater", "Heater"), Variant("progress", "Progress"), Variant("chips", "Metric Row"),
                   Variant("compare", "Reduce Motion Side by Side",
                           note: "The same values on both sides; the right one plays the Reduce Motion version.")],
        states: [.full, .disabled],
        controls: [.toggle("live", "Run", true), .toggle("haptics", "Haptics", true)],
        rules: [35, 38, 39, 40, 42, 43],
        builtFrom: [".rollingNumber(_:)", ".contentTransition(.numericText(value:))", "ProgressRing", "TemperatureSymbol",
                    ".symbolVariableValueMode(.draw)", "Gauge", "ProgressView(value:)", ".symbolEffect(.rotate)",
                    ".targetReachedFeedback(_:)", ".sensoryFeedback(.levelChange)", "MotionPolicy", ".paced(_:value:)"],
        usedIn: ["Printer tab", "Status hero", "Metric chips", "Rich rows", "The print accessory", "Live Activity"],
        whenToUse: "Any number that changes while someone watches: heaters warming, a print's percentage and time left, fan and speed. The digits roll the way the value moves, in tabular digits so nothing beside them jumps; rings, bars and gauges ease to the new value.",
        whenNotToUse: "Values that change faster than they can be read (raw sensor noise): round or smooth them first. Values that only change on a tap: let the control animate itself. Never animate a number that isn't changing to draw the eye.",
        motion: "numericText rolls digits up for a rise and down for a fall, at the slow duration token (0.4 s); rings and gauges ease over the same token; the fan's symbol rotates faster as it spins faster. A heater reaching its target plays a level-change haptic. With Reduce Motion the new value lands at once, the fan is still, and the haptic still plays.",
        snippet: """
        Text(nozzle, format: .number.precision(.fractionLength(0)))
            .rollingNumber(nozzle)
        TemperatureSymbol(current: nozzle, target: 215)
        ProgressRing(value: progress) {
            Text(progress, format: .percent).rollingNumber(progress)
        }
        .targetReachedFeedback(nozzle >= 215)
        """,
        stage: .inline(minHeight: 400),
        added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        LiveValuesStage(context: context)
    }
}

private struct LiveValuesStage: View {
    let context: EntryContext
    @State private var print: PrintSimulation
    @State private var running = true
    @Environment(\.forgeMotion) private var motion

    init(context: EntryContext) {
        self.context = context
        _print = State(initialValue: .sample(context.variant == "progress" ? .printing : .heating))
    }

    var body: some View {
        Group {
            if context.variant == "compare" {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: Tokens.Spacing.l) { compareSides }
                    VStack(spacing: Tokens.Spacing.l) { compareSides }
                }
            } else {
                panel(variant: context.variant)
            }
        }
        .frame(maxWidth: 640)
        .disabled(context.state == .disabled)
        .targetReachedFeedback(print.isWarm, isEnabled: context.flag("haptics"))
        .sensoryFeedback(trigger: print.state) { _, new in context.flag("haptics") ? new.arrivalFeedback : nil }
        .onChange(of: context.variant) { print = .sample(context.variant == "progress" ? .printing : .heating) }
        .rowsAndStatusTicker(context.flag("live") && running && context.state == .full, id: context.variant) { step() }
        .accessibilityIdentifier(context.id("values"))
    }

    @ViewBuilder private var compareSides: some View {
        side(title: "Motion", systemImage: "figure.walk.motion") { panel(variant: "heater") }
        side(title: "Reduce Motion", systemImage: "figure.stand") {
            panel(variant: "heater").environment(\.forgeMotion, MotionPolicy(speed: motion.speed, reduced: true))
        }
    }

    private func side(title: String, systemImage: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            Label(context.text(title), systemImage: systemImage).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            content()
        }
    }

    @ViewBuilder private func panel(variant: String) -> some View {
        switch variant {
        case "progress": ProgressPanel(context: context, print: print, running: $running) { jump() }
        case "chips": ChipsPanel(context: context, print: print)
        default: HeaterPanel(context: context, print: print, running: $running) { target in
            print.nozzleTarget = target
            print.state = target > 0 ? .heating : .idle
        }
        }
    }

    private func step() {
        if print.state == .heating, print.isWarm, context.variant != "chips" {
            // Warm: hold a moment at the target, then cool and heat again, so the roll repeats.
            print.ticks += 1
            if print.ticks % 6 == 0 { print = .sample(.heating) }
            return
        }
        if print.state == .idle {
            // Cooling after Cool: falls until it's at room temperature, and stays until Heat.
            print.nozzle = max(24, print.nozzle - 9)
            return
        }
        if context.variant == "chips", print.state == .heating, print.isWarm { print = .sample(.printing); return }
        print.tick()
        if print.state == .printing, print.progress >= 1 { print = .sample(.printing) }
    }

    private func jump() {
        print.progress = min(1, print.progress + 0.1)
        print.secondsLeft = max(0, print.secondsLeft - 600)
    }
}

// MARK: - Heater

private struct HeaterPanel: View {
    let context: EntryContext
    let print: PrintSimulation
    @Binding var running: Bool
    let setTarget: (Double) -> Void
    @ScaledMetric(relativeTo: .largeTitle) private var symbolSize = Tokens.Spacing.xxxl

    var body: some View {
        let now = RowsAndStatusFormat.degrees(print.nozzle, context)
        let target = RowsAndStatusFormat.degrees(print.nozzleTarget, context)
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            HStack(alignment: .center, spacing: Tokens.Spacing.m) {
                TemperatureSymbol(current: print.nozzle, target: print.nozzleTarget)
                    .font(.system(size: symbolSize))
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                    Text(context.text("Nozzle")).textRole(.caption).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                    HStack(alignment: .firstTextBaseline, spacing: Tokens.Spacing.xxs) {
                        Text(verbatim: now.digits).textRole(.number).font(.system(.largeTitle, weight: .bold))
                            .rollingNumber(now.number)
                        Text(verbatim: print.nozzleTarget > 0 ? "/ \(target.digits) \(target.unit)" : now.unit)
                            .textRole(.caption).font(.title3).foregroundStyle(.secondary)
                    }
                    Text(context.text(status)).textRole(.caption).font(.footnote).foregroundStyle(.secondary)
                        .contentTransition(.interpolate)
                }
                .accessibilityElement(children: .combine)
            }
            Gauge(value: print.heatFraction) { Text(context.text("Nozzle")) }
                .gaugeStyle(.accessoryLinearCapacity)
                .tint(Gradient(colors: HeatScale.colors))
                .paced(.forge(duration: Tokens.Motion.Duration.slow), value: print.heatFraction)
                .accessibilityHidden(true)
            HStack(spacing: Tokens.Spacing.s) {
                Button(context.text("Heat"), systemImage: "flame.fill") { setTarget(215) }.actionButton(.primary)
                    .disabled(print.nozzleTarget == 215)
                Button(context.text("Cool"), systemImage: "snowflake") { setTarget(0) }.actionButton(.secondary)
                    .disabled(print.nozzleTarget == 0)
                Spacer(minLength: 0)
                Button(running ? context.text("Pause") : context.text("Run"), systemImage: running ? "pause.fill" : "play.fill") {
                    running.toggle()
                }
                .labelStyle(.iconOnly)
                .actionButton(.secondary)
                .contentTransition(.symbolEffect(.replace))
            }
        }
        .padding(Tokens.Spacing.l)
        .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
    }

    private var status: String {
        if print.nozzleTarget == 0 { return "Cooling down" }
        return print.isWarm ? "At temperature" : "Heating"
    }
}

// MARK: - Progress

private struct ProgressPanel: View {
    let context: EntryContext
    let print: PrintSimulation
    @Binding var running: Bool
    let jump: () -> Void
    @ScaledMetric(relativeTo: .title) private var ringSide = Tokens.Size.thumbnail * 2.5

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
            HStack(spacing: Tokens.Spacing.l) {
                ProgressRing(value: print.progress, tint: Color(Tokens.Color.Job.inProgress)) {
                    Text(RowsAndStatusFormat.percent(print.progress, context)).textRole(.number)
                        .font(.title.weight(.bold)).rollingNumber(print.progress)
                        .lineLimit(1).minimumScaleFactor(0.6)
                }
                .frame(width: ringSide, height: ringSide)
                VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                    Text(context.text(Samples.models[1].name)).textRole(.header).font(.headline)
                    Label {
                        Text(context.text("\(RowsAndStatusFormat.duration(seconds: print.secondsLeft, context)) left"))
                            .textRole(.number).rollingNumber(Double(-print.secondsLeft))
                    } icon: { Image(systemName: "clock") }
                    .font(.subheadline).foregroundStyle(.secondary)
                    Label {
                        Text(context.text("Layer \(context.number(Double(print.layer))) of \(context.number(Double(print.layers)))"))
                            .textRole(.number).rollingNumber(Double(print.layer))
                    } icon: { Image(systemName: "square.stack.3d.up") }
                    .font(.subheadline).foregroundStyle(.secondary)
                }
            }
            ProgressView(value: print.progress)
                .tint(Color(Tokens.Color.Job.inProgress))
                .paced(.forge(duration: Tokens.Motion.Duration.slow), value: print.progress)
                .accessibilityHidden(true)
            HStack(spacing: Tokens.Spacing.s) {
                Button(context.text("Skip Ahead"), systemImage: "forward.fill", action: jump).actionButton(.primary)
                Button(running ? context.text("Pause") : context.text("Resume"), systemImage: running ? "pause.fill" : "play.fill") {
                    running.toggle()
                }
                .actionButton(.secondary)
                .contentTransition(.symbolEffect(.replace))
            }
        }
        .padding(Tokens.Spacing.l)
        .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
    }
}

// MARK: - Metric row

private struct ChipsPanel: View {
    let context: EntryContext
    let print: PrintSimulation
    @Environment(\.forgeMotion) private var motion

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            PrinterStateBadge(print.state, detail: print.state == .printing ? Text(RowsAndStatusFormat.percent(print.progress, context)) : nil,
                              rolling: print.progress)
            MetricStrip {
                temperature("Nozzle", print.nozzle, target: print.nozzleTarget, systemImage: "flame.fill")
                temperature("Bed", print.bed, target: print.bedTarget, systemImage: "square.stack.fill")
                fan
                MetricChip(Text(context.text("Speed")), value: Text(verbatim: context.number(print.speed)), unit: Text(verbatim: "mm/s"),
                           systemImage: "gauge.with.dots.needle.67percent", tint: Color(Tokens.Color.Data.all[0]), rolling: print.speed)
            }
        }
        .padding(Tokens.Spacing.l)
        .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
    }

    private var fan: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
            HStack(spacing: Tokens.Spacing.xs) {
                // The fan spins with its speed (the symbol language), and stops with motion reduced.
                Image(systemName: "fan.fill")
                    .foregroundStyle(Color(Tokens.Color.Data.all[1]))
                    .symbolEffect(.rotate.byLayer, options: .repeat(.continuous).speed(max(print.fan, 0.1) * 2),
                                  isActive: !motion.reduced && motion.speed > 0 && print.fan > 0.05)
                    .accessibilityHidden(true)
                Text(context.text("Fan")).textRole(.caption).font(.caption.weight(.medium)).foregroundStyle(.secondary)
            }
            Text(RowsAndStatusFormat.percent(print.fan, context)).textRole(.number).font(.title3.weight(.semibold))
                .rollingNumber(print.fan)
        }
        .padding(.horizontal, Tokens.Spacing.m)
        .padding(.vertical, Tokens.Spacing.s)
        .frame(minHeight: Tokens.Size.hitTarget, alignment: .leading)
        .background(.fill.tertiary, in: .rect(cornerRadius: Tokens.Radius.l))
        .accessibilityElement(children: .combine)
    }

    private func temperature(_ label: String, _ celsius: Double, target: Double, systemImage: String) -> some View {
        let degrees = RowsAndStatusFormat.degrees(celsius, context)
        let fraction = target > 0 ? min(celsius / target, 1) : min(celsius / 300, 1)
        return MetricChip(Text(context.text(label)), value: Text(verbatim: degrees.digits), unit: Text(verbatim: degrees.unit),
                          systemImage: systemImage, tint: HeatScale.color(at: fraction),
                          gauge: MetricGauge(value: fraction, gradient: Gradient(colors: HeatScale.colors)),
                          rolling: degrees.number)
    }
}
