// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// Kit pieces the scenes needed that the kit didn't have yet, each with its entry (kit first).
enum SceneKitPrinterEntries {
    static let all: [GalleryEntry] = [temperatureChart, expandableText]

    static let temperatureChart = GalleryEntry(
        id: "kit.temperature-chart", name: "Temperature Chart",
        summary: "Each heater's last minute as a small chart: its reading, its target dashed across, and the drift between.",
        group: .statusAndData, layer: .component, status: .needsReview,
        variants: [Variant("printing", "Printing", note: "Live: a reading a second, drifting around the targets."),
                   Variant("heating", "Heating"), Variant("cooling", "Cooling"), Variant("one", "One Heater")],
        states: [.full, .empty],
        controls: [.textLength],
        rules: [31, 32, 35, 39, 42, 43, 44],
        builtFrom: ["TemperatureChart", "TemperatureSeries", "Chart", "LineMark", "AreaMark", "RuleMark", "PointMark",
                    "HeatScale", ".rollingNumber(_:)", "ViewThatFits"],
        usedIn: ["Printer tab", "A print's page", "Preheat"],
        whenToUse: "A printer's heaters over the last minutes, where drift, overshoot or a heater that can't hold its target matters. One small chart per heater, each scaled around its own target, so a two-degree wobble shows at 215 °C and at 60 °C alike.",
        whenNotToUse: "A single reading (a metric chip), a whole print's history (a chart with axes and selection), or anything that isn't a temperature. Never color a heater with the tint; heaters take the heat scale (rule 32).",
        motion: "A new reading arrives at the trailing edge once a second and the latest value rolls in place. With Reduce Motion the value changes at once.",
        snippet: """
        TemperatureChart([
            TemperatureSeries(id: "nozzle", name: Text("Nozzle"), readings: nozzle, target: 215,
                              color: HeatScale.color(at: 1), value: Text("215 °C"), targetLabel: Text("Target 215 °C")),
            TemperatureSeries(id: "bed", name: Text("Bed"), readings: bed, target: 60,
                              color: HeatScale.color(at: 0.66), value: Text("60 °C"), targetLabel: Text("Target 60 °C")),
        ])
        """,
        stage: .inline(minHeight: 320), added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        TemperatureChartStage(context: context)
    }

    static let expandableText = GalleryEntry(
        id: "kit.expandable-text", name: "Expandable Text",
        summary: "A long description collapsed to a few lines, with More to read the rest in place.",
        group: .listsAndRows, layer: .component, status: .needsReview,
        variants: [Variant("more", "More"), Variant("less", "More and Less"), Variant("short", "Short Text")],
        states: [.full],
        controls: [.textLength, .count("lines", "Lines collapsed", 1...6, initial: 3)],
        rules: [35, 39, 43, 44, 49],
        builtFrom: ["ExpandableText", "Text.lineLimit(_:)", "Button", ".buttonStyle(.borderless)", ".onGeometryChange"],
        usedIn: ["Model page", "Story pages", "What's New"],
        whenToUse: "Prose that's worth having but not worth the screen: a model's description, a story's summary, release notes. More shows only when the text is cut, so short text is never followed by a button that does nothing.",
        whenNotToUse: "Anything people need before acting (warnings, a license's terms): show it whole. Lists of facts: use rows or chips.",
        motion: "More opens the text downward in place with the standard motion token; Less closes it. With Reduce Motion it changes at once.",
        snippet: """
        ExpandableText(Text(model.description), lineLimit: 3, more: Text("More"))
        """,
        stage: .inline(minHeight: 260), added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        ExpandableTextStage(context: context)
    }
}

private struct TemperatureChartStage: View {
    let context: EntryContext

    var body: some View {
        Group {
            if context.state == .empty || context.isOffline {
                ContentUnavailableView {
                    Label(context.text("No Readings Yet"), systemImage: "thermometer.medium.slash")
                } description: {
                    Text(context.text(context.isOffline ? "The printer isn't connected." : "Temperatures appear once the printer answers."))
                }
            } else if context.variant == "printing" || context.variant == "one" {
                Color.clear.livePrint { print in
                    TemperatureChart(series(print))
                }
            } else {
                TemperatureChart(series(nil))
            }
        }
        .inSurface()
        .frame(maxWidth: Tokens.Layout.Width.medium)
    }

    private func series(_ print: LivePrint?) -> [TemperatureSeries] {
        let nozzle: [Double]
        let bed: [Double]
        let nozzleTarget: Double?
        let bedTarget: Double?
        switch (context.variant, print) {
        case (_, let print?):
            nozzle = print.readings(of: \.nozzle)
            bed = print.readings(of: \.bed)
            nozzleTarget = print.nozzleTargetNow
            bedTarget = print.bedTargetNow
        case ("heating", _):
            nozzle = (0..<60).map { 24 + (180 - 24) * (1 - exp(-Double($0) / 25)) }
            bed = (0..<60).map { 23 + (58 - 23) * (1 - exp(-Double($0) / 18)) }
            nozzleTarget = LivePrint.nozzleTarget
            bedTarget = LivePrint.bedTarget
        default:
            nozzle = (0..<60).map { max(40, LivePrint.nozzleTarget - Double($0) * 2.2) }
            bed = (0..<60).map { max(30, LivePrint.bedTarget - Double($0) * 0.4) }
            nozzleTarget = nil
            bedTarget = nil
        }
        let all = [heater("nozzle", "Nozzle", nozzle, nozzleTarget, color: HeatScale.color(at: 1)),
                   heater("bed", "Bed", bed, bedTarget, color: HeatScale.color(at: 0.66))]
        return context.variant == "one" ? [all[0]] : all
    }

    private func heater(_ id: String, _ name: String, _ celsius: [Double], _ target: Double?, color: Color) -> TemperatureSeries {
        TemperatureSeries(id: id, name: Text(context.text(name)),
                          readings: celsius.map { context.sceneDegrees($0).number },
                          target: target.map { context.sceneDegrees($0).number }, color: color,
                          value: Text(context.temperature(celsius.last ?? 0)),
                          targetLabel: target.map { Text(context.text("Target \(context.temperature($0))")) })
    }
}

private struct ExpandableTextStage: View {
    let context: EntryContext

    private var words: String {
        context.variant == "short"
            ? context.text("Prints in under an hour, no supports.")
            : context.text(Samples.description(of: Samples.models[0]),
                           long: Samples.description(of: Samples.models[0]) + " " + Samples.description(of: Samples.models[3]))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            Text(context.text("Description")).textRole(.header).font(.title3.bold())
            ExpandableText(Text(words), lineLimit: context.count("lines"), more: Text(context.text("More")),
                           less: context.variant == "less" ? Text(context.text("Less")) : nil)
                .id("\(context.variant)-\(context.count("lines"))")
                .accessibilityIdentifier(context.id("text"))
        }
        .frame(maxWidth: Tokens.Layout.Width.medium, alignment: .leading)
    }
}
