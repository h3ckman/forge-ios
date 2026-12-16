// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension RowsAndStatusPatternEntries {
    static let metricChips = GalleryEntry(
        id: "kit.metric-chips", name: "Metric Chips & Stat Tiles",
        summary: "Small rounded tiles with a value, its unit, a label and a trend, in a scrolling row or a grid.",
        group: .statusAndData, layer: .pattern, status: .needsReview,
        variants: [Variant("strip", "Scrolling Row"), Variant("tiles", "Stat Tiles"), Variant("gauges", "With Gauges"),
                   Variant("trends", "Trends"), Variant("chip-grid", "Chip Grid")],
        states: [.full, .empty, .loading],
        controls: [.textLength, .toggle("live", "Live values", true), .toggle("symbols", "Symbols", true)],
        rules: [31, 32, 35, 41, 42, 44, 47],
        builtFrom: ["MetricChip", "LabeledContent", "MetricChipLabeledContentStyle", ".labeledContentStyle(.metricChip)", "StatTile", "GroupBox", "CardGroupBoxStyle: GroupBoxStyle", "MetricStrip", "MetricGrid", "Sparkline", "StatChart", "Gauge", ".gaugeStyle(.accessoryLinearCapacity)",
                    ".gaugeStyle(.accessoryCircularCapacity)", ".tint(Gradient(colors:))", "Chart", "BarMark", "RuleMark", "LineMark", "AreaMark", ".contentTransition(.numericText(value:))",
                    "LazyVGrid(columns: [GridItem(.adaptive(minimum:))])"],
        usedIn: ["Printer tab (live temperatures, fan, speed)", "A print's summary", "Slicing results", "Filament (spools left)"],
        whenToUse: "A few numbers read at a glance, side by side: a printer's temperatures under its hero, a print's results, a week's totals. Chips for a row inside a card; stat tiles for a grid on a page, with their sparklines.",
        whenNotToUse: "One number that matters most: that's the hero's big value. Long lists of values: use rows with LabeledContent. A chart people read in detail: use a chart with axes.",
        motion: "Values roll in place as they change, gauges and sparklines ease to their new values. With Reduce Motion the new values land at once.",
        snippet: """
        MetricStrip {
            MetricChip(Text("Nozzle"), value: Text(nozzle, format: .number), unit: Text("°C"),
                       systemImage: "flame.fill", tint: HeatScale.color(at: nozzle / target), rolling: nozzle, gauge: {
                Gauge(value: nozzle / target) { Text("Nozzle") }
                    .tint(Gradient(colors: HeatScale.colors))
            })
            MetricChip(Text("Fan"), value: Text(fan, format: .percent), systemImage: "fan.fill", dial: {
                Gauge(value: fan) { Text("Fan") } currentValueLabel: { Text(fan, format: .percent) }
            })
        }
        MetricGrid {
            StatTile(Text("Filament"), value: Text(grams, format: .number), unit: Text("g"),
                     systemImage: "scalemass.fill", tint: Color(Tokens.Color.Data.all[2]),
                     trend: MetricTrend(.up, Text("+12% on last week")), history: perDay)
        }
        """,
        stage: .inline(minHeight: 300),
        added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        MetricsStage(context: context)
    }
}

private struct MetricsStage: View {
    let context: EntryContext
    @State private var print = PrintSimulation.sample(.printing)

    private var isEmpty: Bool { context.state == .empty }

    var body: some View {
        Group {
            switch context.variant {
            case "tiles": tiles
            case "gauges": gauges
            case "trends": trends
            case "chip-grid": chipGrid
            default: strip
            }
        }
        .frame(maxWidth: 720, alignment: .leading)
        .printingPlaceholder(isLoading: context.state == .loading, in: .rect(cornerRadius: Tokens.Radius.l))
        .rowsAndStatusTicker(context.flag("live") && context.state == .full, id: context.variant) { print.tick() }
        .accessibilityIdentifier(context.id("metrics"))
    }

    private func symbol(_ name: String) -> String? { context.flag("symbols") ? name : nil }

    /// "—" where there's no value yet, keeping the chip's place (the in-place empty value).
    private func shown(_ digits: String) -> Text { Text(verbatim: isEmpty ? "—" : digits) }

    // MARK: Scrolling row: a printer's live values

    private var strip: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            Text(context.text(Samples.printers[0].name)).textRole(.header).font(.headline)
            MetricStrip {
                temperature("Nozzle", print.nozzle, target: print.nozzleTarget, systemImage: "flame.fill")
                temperature("Bed", print.bed, target: print.bedTarget, systemImage: "square.stack.fill")
                MetricChip(Text(context.text("Fan")), value: shown(RowsAndStatusFormat.percent(print.fan, context)),
                           systemImage: symbol("fan.fill"), tint: Color(Tokens.Color.Data.all[1]), rolling: print.fan)
                MetricChip(Text(context.text("Speed")), value: shown(context.number(print.speed)), unit: Text(verbatim: "mm/s"),
                           systemImage: symbol("gauge.with.dots.needle.67percent"), tint: Color(Tokens.Color.Data.all[0]), rolling: print.speed)
                MetricChip(Text(context.text("Layer")), value: shown("\(context.number(Double(print.layer))) / \(context.number(Double(print.layers)))"),
                           systemImage: symbol("square.stack.3d.up"), tint: Color(Tokens.Color.Data.all[3]), rolling: Double(print.layer))
                MetricChip(Text(context.text("Left")), value: shown(RowsAndStatusFormat.duration(seconds: print.secondsLeft, context)),
                           systemImage: symbol("clock"), tint: Color(Tokens.Color.Job.inProgress), rolling: Double(-print.secondsLeft))
            }
        }
    }

    /// A heater's chip: its gauge under the value, or as a dial in its place.
    @ViewBuilder private func temperature(_ label: String, _ celsius: Double, target: Double, systemImage: String,
                                          dial: Bool = false) -> some View {
        let degrees = RowsAndStatusFormat.degrees(celsius, context)
        let fraction = target > 0 ? min(celsius / target, 1) : 0
        let tint = isEmpty ? Color.secondary : HeatScale.color(at: fraction)
        if dial, !isEmpty {
            MetricChip(Text(context.text(label)), value: shown(degrees.digits), unit: Text(verbatim: degrees.unit),
                       systemImage: symbol(systemImage), tint: tint, rolling: degrees.number, dial: {
                Gauge(value: fraction) { Text(context.text(label)) } currentValueLabel: { shown(degrees.digits) }
                    .tint(Gradient(colors: HeatScale.colors))
            })
        } else {
            MetricChip(Text(context.text(label)), value: shown(degrees.digits), unit: Text(verbatim: degrees.unit),
                       systemImage: symbol(systemImage), tint: tint, rolling: degrees.number, gauge: {
                if !isEmpty {
                    Gauge(value: fraction) { Text(context.text(label)) }
                        .tint(Gradient(colors: HeatScale.colors))
                }
            })
        }
    }

    // MARK: Stat tiles: a week of printing

    private var tiles: some View {
        let grams = Samples.gramsPerDay.map { Double($0.grams) }
        return VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            SectionHeader(Text(context.text("This week")))
            MetricGrid(minimumWidth: Tokens.Size.thumbnail * 3.5) {
                StatTile(Text(context.text("Filament")), value: shown(context.number(grams.reduce(0, +))), unit: Text(verbatim: "g"),
                         systemImage: "scalemass.fill", tint: Color(Tokens.Color.Data.all[2]),
                         trend: isEmpty ? nil : MetricTrend(.up, Text(context.text("+12% on last week"))),
                         history: isEmpty ? [] : grams, caption: Text(context.text("Updated just now")))
                StatTile(Text(context.text("Prints")), value: shown(context.number(23)), systemImage: "square.stack.3d.up.fill",
                         tint: Color(Tokens.Color.Data.all[0]),
                         trend: isEmpty ? nil : MetricTrend(.down, Text(context.text("2 fewer than last week"))),
                         history: isEmpty ? [] : [4, 5, 2, 3, 6, 2, 1], caption: Text(context.text("21 finished, 2 failed")))
                StatTile(Text(context.text("Success")), value: shown(RowsAndStatusFormat.percent(0.91, context)),
                         systemImage: "checkmark.seal.fill", tint: Color(Tokens.Color.Job.done),
                         trend: isEmpty ? nil : MetricTrend(.steady, Text(context.text("Same as usual"))),
                         history: isEmpty ? [] : [0.88, 0.9, 0.86, 0.93, 0.91, 0.92, 0.91])
                StatTile(Text(context.text("Nozzle")), value: shown(RowsAndStatusFormat.degrees(print.nozzle, context).digits),
                         unit: Text(verbatim: RowsAndStatusFormat.degrees(print.nozzle, context).unit), systemImage: "flame.fill",
                         tint: Color(Tokens.Color.Printer.heating), history: isEmpty ? [] : print.nozzleHistory,
                         caption: Text(context.text("Live from \(Samples.printers[0].name)")),
                         rolling: RowsAndStatusFormat.degrees(print.nozzle, context).number)
            }
        }
    }

    // MARK: Gauges: heaters and spools

    private var gauges: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
            VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                Text(context.text("Heaters")).textRole(.header).font(.headline)
                MetricStrip {
                    temperature("Nozzle", print.nozzle, target: print.nozzleTarget, systemImage: "flame.fill", dial: true)
                    temperature("Bed", print.bed, target: print.bedTarget, systemImage: "square.stack.fill", dial: true)
                    temperature("Chamber", 38, target: 45, systemImage: "cube.transparent", dial: true)
                }
            }
            VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                Text(context.text("Spools")).textRole(.header).font(.headline)
                MetricGrid(minimumWidth: Tokens.Size.thumbnail * 3) {
                    ForEach(Samples.filaments) { filament in
                        spool(filament)
                    }
                }
            }
        }
    }

    /// A spool's chip: how much is left on a gauge in the filament's color, or, with nothing to
    /// measure yet, whether it's running low.
    @ViewBuilder private func spool(_ filament: Samples.Filament) -> some View {
        let label = Text(context.text(filament.name))
        let value = shown(context.number(filament.remaining * 1_000))
        if isEmpty {
            MetricChip(label, value: value, unit: Text(verbatim: "g"), systemImage: symbol("circle.circle.fill"), tint: filament.color,
                       trend: filament.remaining < 0.1 ? MetricTrend(.down, Text(context.text("Running low")),
                                                                     tint: Color(Tokens.Color.Job.failed)) : nil)
        } else {
            MetricChip(label, value: value, unit: Text(verbatim: "g"), systemImage: symbol("circle.circle.fill"), tint: filament.color,
                       gauge: {
                Gauge(value: filament.remaining) { label }
                    .tint(filament.color)
            })
        }
    }

    // MARK: Trends

    private var trends: some View {
        MetricStrip {
            MetricChip(Text(context.text("Print time")), value: shown(RowsAndStatusFormat.duration(seconds: 51_840, context)),
                       systemImage: symbol("clock"), tint: Color(Tokens.Color.Data.all[0]),
                       trend: MetricTrend(.up, Text(context.text("+3 hr"))))
            MetricChip(Text(context.text("Failures")), value: shown(context.number(2)), systemImage: symbol("xmark.octagon"),
                       tint: Color(Tokens.Color.Job.failed), trend: MetricTrend(.down, Text(context.text("−1")), tint: Color(Tokens.Color.Job.done)))
            MetricChip(Text(context.text("Waste")), value: shown(context.number(18)), unit: Text(verbatim: "g"),
                       systemImage: symbol("trash"), tint: Color(Tokens.Color.Data.all[4]),
                       trend: MetricTrend(.steady, Text(context.text("Steady"))))
            MetricChip(Text(context.text("Speed")), value: shown(context.number(print.speed)), unit: Text(verbatim: "mm/s"),
                       systemImage: symbol("gauge.with.dots.needle.67percent"), tint: Color(Tokens.Color.Data.all[0]),
                       trend: print.speed >= 180 ? MetricTrend(.up, Text(context.text("Walls"))) :
                           MetricTrend(.down, Text(context.text("Infill"))),
                       rolling: print.speed)
        }
    }

    // MARK: Chip grid: a slice's results

    private var chipGrid: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            Text(context.text(Samples.models[1].name)).textRole(.header).font(.headline)
            MetricGrid(minimumWidth: Tokens.Size.thumbnail * 2.75) {
                MetricChip(Text(context.text("Print time")), value: shown(RowsAndStatusFormat.duration(seconds: 7_080, context)),
                           systemImage: symbol("clock"), tint: Color(Tokens.Color.Data.all[0]))
                MetricChip(Text(context.text("Filament")), value: shown(context.number(31)), unit: Text(verbatim: "g"),
                           systemImage: symbol("scalemass"), tint: Color(Tokens.Color.Data.all[2]))
                MetricChip(Text(context.text("Length")), value: shown(context.number(10.4, fractionDigits: 1)),
                           unit: Text(verbatim: "m"), systemImage: symbol("ruler"), tint: Color(Tokens.Color.Data.all[1]))
                MetricChip(Text(context.text("Layers")), value: shown(context.number(200)), systemImage: symbol("square.stack.3d.up"),
                           tint: Color(Tokens.Color.Data.all[3]))
                MetricChip(Text(context.text("Layer height")), value: shown(context.length(0.2, fractionDigits: 2)),
                           systemImage: symbol("arrow.up.and.down"), tint: Color(Tokens.Color.Data.all[5]))
                MetricChip(Text(context.text("Supports")), value: Text(context.text(isEmpty ? "—" : "None")),
                           systemImage: symbol("building.columns"), tint: Color(Tokens.Color.Data.all[4]))
            }
        }
    }
}
