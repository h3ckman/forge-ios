// SPDX-License-Identifier: AGPL-3.0-only
import Charts
import ForgeUI
import SwiftUI

/// How Swift Charts combine with gauges, numbers and lists into the summaries an app shows
/// (`docs/gallery.md`). Each variant is one composite; the last is outside Thingforge, to
/// show the pattern isn't ours alone.
enum ChartCompositeEntries {
    static let all: [GalleryEntry] = [chartComposites]

    static let chartComposites = GalleryEntry(
        id: "native.chart-composites", name: "Chart composites",
        summary: "Charts with a gauge, numbers and a list: a dashboard strip, a summary, a history.",
        group: .statusAndData, layer: .native, status: .draft,
        variants: [Variant("dashboard", "Print Dashboard"), Variant("filament", "Filament Summary"),
                   Variant("history", "Print History"), Variant("fitness", "Weekly Activity")],
        states: [.full, .empty, .loading],
        controls: [.textLength, .toggle("annotations", "Annotations", true)],
        rules: [3, 22, 32, 35, 41, 42, 44],
        builtFrom: ["Chart", "LineMark", "AreaMark", "BarMark", "SectorMark", "PointMark", "RuleMark", "Gauge",
                    ".gaugeStyle(.accessoryCircularCapacity)", ".chartForegroundStyleScale", ".chartBackground",
                    "ContentUnavailableView", ".redacted(reason: .placeholder)", "@Environment(\\.horizontalSizeClass)"],
        usedIn: ["Not yet: the Printer tab, Filament, print history"],
        whenToUse: "A page that answers one question at a glance: how's this print going, what have I used, how reliable is this printer. Lead with the number that answers it, one chart for the trend and one for the parts, then the details. Side by side at regular width, stacked at compact.",
        whenNotToUse: "More than three charts in one place, charts that repeat the same number, or a chart where one number says it. Never color alone for an outcome: each also has a symbol or a word (rule 42).",
        motion: "Charts draw in place when their data arrives; values change without moving the layout. With Reduce Motion they appear at once.",
        snippet: """
        HStack {
            Chart(history) { LineMark(x: .value("Minute", $0.minute), y: .value("°C", $0.celsius)) }
            Gauge(value: progress) { Text("Progress") }
                .gaugeStyle(.accessoryCircularCapacity)
            MetricGrid(metrics)
        }
        """,
        stage: .inline(minHeight: 460), backdrop: .grouped, branchesAtRegularWidth: true
    ) { context in
        ChartCompositeStage(context: context)
    }
}

// MARK: - Stage

private struct ChartCompositeStage: View {
    let context: EntryContext
    @Environment(\.horizontalSizeClass) private var sizeClass

    private var wide: Bool { sizeClass == .regular }

    var body: some View {
        Group {
            if context.state == .empty {
                empty
            } else {
                switch context.variant {
                case "filament": FilamentSummary(context: context, wide: wide)
                case "history": PrintHistory(context: context, wide: wide)
                case "fitness": WeeklyActivity(context: context, wide: wide)
                default: PrintDashboard(context: context, wide: wide)
                }
            }
        }
        .environment(\.compositeLoading, context.state == .loading)
        .frame(maxWidth: wide ? 900 : 520)
        .accessibilityIdentifier(context.id("composite"))
    }

    private var empty: some View {
        let (title, symbol, detail, action): (String, String, String, String) = switch context.variant {
        case "filament": ("No filament used yet", "circle.circle", "Totals appear after your first print.", "Add a Spool")
        case "history": ("No prints yet", "clock.arrow.circlepath", "Finished, failed and canceled prints appear here.", "Choose a Model")
        case "fitness": ("No activity this week", "figure.walk", "Your week fills in as you move.", "Start a Workout")
        default: ("Nothing printing", "printer", "Temperatures and progress appear when a print starts.", "Choose a Model")
        }
        return ContentUnavailableView {
            Label(context.text(title), systemImage: symbol)
        } description: {
            Text(context.text(detail))
        } actions: {
            Button(context.text(action)) {}
                .actionButton(.secondary)
                .accessibilityIdentifier(context.id("empty-action"))
        }
        .padding(Tokens.Spacing.l)
        .frame(maxWidth: .infinity)
        .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
    }
}

extension EnvironmentValues {
    /// The composite is waiting for its data: cards keep their layout, with placeholders.
    @Entry fileprivate var compositeLoading = false
}

// MARK: - Shared pieces

/// A solid card with a title over one part of a composite (rule 34). While loading, its
/// chart area holds a spinner in place and its words become placeholders (rule 22).
private struct CompositeCard<Content: View>: View {
    let title: String
    var subtitle: String?
    var chartHeight: CGFloat?
    @ViewBuilder let content: Content
    @Environment(\.compositeLoading) private var loading

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(title).font(.headline)
                if let subtitle { Text(subtitle).font(.footnote).foregroundStyle(.secondary) }
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            Group {
                if loading, chartHeight != nil {
                    ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    content
                }
            }
            .frame(height: chartHeight)
        }
        .padding(Tokens.Spacing.l)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
        .redacted(reason: loading ? .placeholder : [])
    }
}

/// One number with its label: the chips beside a chart.
private struct Metric: Identifiable {
    let id: String
    let label: String
    let value: String
    let systemImage: String
}

private struct MetricGrid: View {
    let metrics: [Metric]
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let columns = typeSize.isAccessibilitySize ? 1 : 2
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Tokens.Spacing.s, alignment: .topLeading), count: columns),
                  alignment: .leading, spacing: Tokens.Spacing.s) {
            ForEach(metrics) { metric in
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                    Label(metric.label, systemImage: metric.systemImage)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(metric.value).font(.forge(Tokens.Typography.numeric))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(Tokens.Spacing.s)
                .background(Backdrop.groupedBackground, in: .rect(cornerRadius: Tokens.Radius.m))
                .accessibilityElement(children: .combine)
            }
        }
    }
}

/// Lays parts out in a row at regular width and stacked at compact (rule 3).
private struct CompositeLayout<Content: View>: View {
    let wide: Bool
    @ViewBuilder let content: Content

    var body: some View {
        if wide {
            HStack(alignment: .top, spacing: Tokens.Spacing.m) { content }.fixedSize(horizontal: false, vertical: true)
        } else {
            VStack(spacing: Tokens.Spacing.m) { content }
        }
    }
}

private enum Palette {
    static let hot = Color(Tokens.Brand.Temperature.stop4)
    static let success = Color(Tokens.Color.Status.success)
    static let critical = Color(Tokens.Color.Status.critical)
    static let neutral = Color(Tokens.Color.Printer.offline)
}

// MARK: - Print dashboard

private struct PrintDashboard: View {
    let context: EntryContext
    let wide: Bool

    var body: some View {
        CompositeLayout(wide: wide) {
            CompositeCard(title: context.text("Nozzle"), subtitle: context.text("Last 30 minutes"), chartHeight: 150) {
                temperatureChart
            }
            .frame(minWidth: wide ? 320 : nil)
            CompositeCard(title: context.text("Ender 3 Pro", long: "Ender 3 Pro in the workshop"),
                          subtitle: context.text("tower.3mf")) {
                HStack(alignment: .center, spacing: Tokens.Spacing.l) {
                    Gauge(value: 0.42) {
                        Text(context.text("Progress"))
                    } currentValueLabel: {
                        Text(0.42, format: .percent.precision(.fractionLength(0)))
                    }
                    .gaugeStyle(.accessoryCircularCapacity)
                    .tint(Color(Tokens.Color.Printer.printing))
                    .accessibilityIdentifier(context.id("gauge"))
                    MetricGrid(metrics: [
                        Metric(id: "layer", label: context.text("Layer"), value: "112 / 268", systemImage: "square.stack.3d.up"),
                        Metric(id: "left", label: context.text("Left"), value: context.text("1 h 12 min"), systemImage: "clock"),
                        Metric(id: "filament", label: context.text("Filament"), value: "31 g", systemImage: "circle.circle"),
                        Metric(id: "speed", label: context.text("Speed"), value: "100 %", systemImage: "gauge.with.dots.needle.67percent"),
                    ])
                }
            }
        }
    }

    private var temperatureChart: some View {
        Chart {
            ForEach(Samples.nozzleHistory, id: \.minute) { sample in
                AreaMark(x: .value("Minute", sample.minute), y: .value("Temperature", sample.celsius))
                    .foregroundStyle(LinearGradient(colors: [Palette.hot.opacity(0.35), Palette.hot.opacity(0.02)],
                                                    startPoint: .top, endPoint: .bottom))
                    .interpolationMethod(.monotone)
                LineMark(x: .value("Minute", sample.minute), y: .value("Temperature", sample.celsius))
                    .foregroundStyle(Palette.hot)
                    .interpolationMethod(.monotone)
            }
            RuleMark(y: .value("Target", 215))
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                .foregroundStyle(.secondary)
                .annotation(position: .bottom, alignment: .leading) {
                    if context.flag("annotations") {
                        Text(context.text("Target 215 °C")).font(.caption2).foregroundStyle(.secondary)
                    }
                }
        }
        .chartYScale(domain: 0...250)
        .chartXScale(domain: 0...29)
        .chartXAxis(.hidden)
        .accessibilityLabel(Text(context.text("Nozzle temperature, reaching its target of 215 °C")))
    }
}

// MARK: - Filament summary

private struct FilamentSummary: View {
    let context: EntryContext
    let wide: Bool

    private struct Slice: Identifiable {
        var id: String { material }
        let material: String
        let grams: Int
        let color: Color
    }

    /// Grams by material from the sample models, colored by each material's spool (rule 32).
    private var slices: [Slice] {
        let colors: [String: Color] = ["PLA": .orange, "PETG": Color(white: 0.35), "TPU": .cyan, "PLA Silk": .pink, "ASA": .green]
        let totals = Dictionary(grouping: Samples.models, by: \.material).mapValues { $0.reduce(0) { $0 + $1.grams } }
        return totals.sorted { $0.value > $1.value }.map { Slice(material: $0.key, grams: $0.value, color: colors[$0.key] ?? .gray) }
    }

    private var total: Int { slices.reduce(0) { $0 + $1.grams } }

    var body: some View {
        CompositeLayout(wide: wide) {
            CompositeCard(title: context.text("By material"), subtitle: context.text("This month"), chartHeight: 180) {
                donut
            }
            CompositeCard(title: context.text("Grams per day"), subtitle: context.text("This week"), chartHeight: 180) {
                perDay
            }
            .frame(minWidth: wide ? 280 : nil)
            CompositeCard(title: context.text("Totals")) {
                MetricGrid(metrics: [
                    Metric(id: "used", label: context.text("Used"), value: "\(total) g", systemImage: "scalemass"),
                    Metric(id: "week", label: context.text("This week"), value: "\(Samples.gramsPerDay.reduce(0) { $0 + $1.grams }) g",
                           systemImage: "calendar"),
                    Metric(id: "spools", label: context.text("Spools"), value: "\(Samples.filaments.count)", systemImage: "circle.circle"),
                    Metric(id: "low", label: context.text("Running low"), value: context.text("Paper White"),
                           systemImage: "exclamationmark.triangle"),
                ])
            }
        }
    }

    private var donut: some View {
        Chart(slices) { slice in
            SectorMark(angle: .value("Grams", slice.grams), innerRadius: .ratio(0.62), angularInset: 1.5)
                .cornerRadius(Tokens.Radius.s / 2)
                .foregroundStyle(by: .value("Material", slice.material))
                .accessibilityLabel(Text(slice.material))
                .accessibilityValue(Text(verbatim: "\(slice.grams) g"))
        }
        .chartForegroundStyleScale(domain: slices.map(\.material), range: slices.map(\.color))
        .chartLegend(position: .trailing, alignment: .center)
        .chartBackground { proxy in
            GeometryReader { geometry in
                if let frame = proxy.plotFrame.map({ geometry[$0] }) {
                    VStack(spacing: 0) {
                        Text(verbatim: "\(total) g").font(.forge(Tokens.Typography.numeric))
                        Text(context.text("used")).font(.caption2).foregroundStyle(.secondary)
                    }
                    .position(x: frame.midX, y: frame.midY)
                }
            }
        }
    }

    private var perDay: some View {
        let average = Double(Samples.gramsPerDay.reduce(0) { $0 + $1.grams }) / Double(Samples.gramsPerDay.count)
        return Chart {
            ForEach(Samples.gramsPerDay, id: \.day) { day in
                BarMark(x: .value("Day", context.text(day.day)), y: .value("Grams", day.grams))
                    .foregroundStyle(Color.orange.gradient)
                    .cornerRadius(Tokens.Radius.s / 2)
            }
            if context.flag("annotations") {
                RuleMark(y: .value("Average", average))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    .foregroundStyle(.secondary)
                    .annotation(position: .top, alignment: .trailing) {
                        Text(context.text("Average \(Int(average)) g")).font(.caption2).foregroundStyle(.secondary)
                    }
            }
        }
    }
}

// MARK: - Print history

private struct PrintHistory: View {
    let context: EntryContext
    let wide: Bool

    private struct Week: Identifiable {
        var id: String { "\(week)-\(outcome)" }
        let week: Int
        let outcome: String
        let count: Int
    }

    /// Eight made-up weeks of prints by outcome.
    private static let counts: [(done: Int, failed: Int, canceled: Int)] = [
        (6, 2, 1), (8, 1, 0), (5, 3, 1), (9, 1, 1), (11, 1, 0), (7, 0, 1), (10, 1, 0), (12, 0, 1),
    ]

    private var done: String { context.text("Done") }
    private var failed: String { context.text("Failed") }
    private var canceled: String { context.text("Canceled") }

    private var weeks: [Week] {
        Self.counts.enumerated().flatMap { index, week in
            [Week(week: index + 1, outcome: done, count: week.done), Week(week: index + 1, outcome: failed, count: week.failed),
             Week(week: index + 1, outcome: canceled, count: week.canceled)]
        }
    }

    var body: some View {
        VStack(spacing: Tokens.Spacing.m) {
            CompositeLayout(wide: wide) {
                CompositeCard(title: context.text("Prints by outcome"), subtitle: context.text("Last 8 weeks"), chartHeight: 170) {
                    outcomes
                }
                CompositeCard(title: context.text("Success rate"), subtitle: context.text("90 % this week"), chartHeight: 170) {
                    successRate
                }
            }
            CompositeCard(title: context.text("Recent")) {
                VStack(spacing: 0) {
                    ForEach(Samples.prints) { print in
                        row(print)
                        if print.id != Samples.prints.last?.id { Divider() }
                    }
                }
            }
        }
    }

    private var outcomes: some View {
        Chart(weeks) { week in
            BarMark(x: .value("Week", week.week), y: .value("Prints", week.count))
                .foregroundStyle(by: .value("Outcome", week.outcome))
        }
        .chartForegroundStyleScale([done: Palette.success, failed: Palette.critical, canceled: Palette.neutral])
        .chartXAxis { AxisMarks(values: .stride(by: 1)) { AxisValueLabel() } }
        .chartLegend(position: .bottom)
    }

    private var successRate: some View {
        let rates = Self.counts.enumerated().map { index, week in
            (week: index + 1, rate: Double(week.done) / Double(week.done + week.failed + week.canceled) * 100)
        }
        return Chart {
            ForEach(rates, id: \.week) { point in
                LineMark(x: .value("Week", point.week), y: .value("Success", point.rate))
                    .foregroundStyle(Palette.success)
                    .interpolationMethod(.monotone)
                PointMark(x: .value("Week", point.week), y: .value("Success", point.rate))
                    .foregroundStyle(Palette.success)
                    .symbolSize(30)
            }
            if context.flag("annotations") {
                RuleMark(y: .value("Goal", 90))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    .foregroundStyle(.secondary)
                    .annotation(position: .bottom, alignment: .leading) {
                        Text(context.text("Goal 90 %")).font(.caption2).foregroundStyle(.secondary)
                    }
            }
        }
        .chartYScale(domain: 0...100)
        .chartXAxis { AxisMarks(values: .stride(by: 1)) { AxisValueLabel() } }
    }

    private func row(_ print: Samples.Print) -> some View {
        let (symbol, color, word): (String, Color, String) = switch print.outcome {
        case .done: ("checkmark.circle.fill", Palette.success, done)
        case .failed: ("xmark.octagon.fill", Palette.critical, failed)
        case .canceled: ("minus.circle.fill", Palette.neutral, canceled)
        }
        return HStack(spacing: Tokens.Spacing.m) {
            Image(systemName: symbol).foregroundStyle(color).imageScale(.large)
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(context.text(print.model)).font(.body)
                Text(context.text(print.printer)).font(.footnote).foregroundStyle(.secondary)
            }
            Spacer(minLength: Tokens.Spacing.s)
            VStack(alignment: .trailing, spacing: Tokens.Spacing.xxs) {
                Text(word).font(.footnote)
                Text(verbatim: "\(print.minutes) min").font(.footnote.monospacedDigit()).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, Tokens.Spacing.s)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Weekly activity (outside Thingforge)

private struct WeeklyActivity: View {
    let context: EntryContext
    let wide: Bool

    private static let days: [(day: String, steps: Int, minutes: Int)] = [
        ("Mon", 6_200, 24), ("Tue", 9_800, 41), ("Wed", 4_100, 12), ("Thu", 11_300, 55),
        ("Fri", 8_700, 38), ("Sat", 13_900, 72), ("Sun", 7_400, 30),
    ]
    private static let goal = 8_000

    var body: some View {
        CompositeLayout(wide: wide) {
            CompositeCard(title: context.text("Steps"), subtitle: context.text("This week"), chartHeight: 170) {
                steps
            }
            .frame(minWidth: wide ? 300 : nil)
            CompositeCard(title: context.text("Active minutes"), subtitle: context.text("Daily"), chartHeight: 170) {
                minutes
            }
            CompositeCard(title: context.text("Week")) {
                HStack(alignment: .center, spacing: Tokens.Spacing.l) {
                    Gauge(value: 4, in: 0...5) {
                        Text(context.text("Workouts"))
                    } currentValueLabel: {
                        Text(verbatim: "4/5")
                    }
                    .gaugeStyle(.accessoryCircularCapacity)
                    .tint(.green)
                    MetricGrid(metrics: [
                        Metric(id: "distance", label: context.text("Distance"), value: "42 km", systemImage: "figure.walk"),
                        Metric(id: "energy", label: context.text("Energy"), value: "2 840 kcal", systemImage: "flame"),
                    ])
                }
            }
        }
    }

    private var steps: some View {
        Chart {
            ForEach(Self.days, id: \.day) { day in
                BarMark(x: .value("Day", context.text(day.day)), y: .value("Steps", day.steps))
                    .foregroundStyle(day.steps >= Self.goal ? Color.green.gradient : Color.gray.gradient)
                    .cornerRadius(Tokens.Radius.s / 2)
                    .accessibilityValue(Text(day.steps >= Self.goal ? context.text("\(day.steps), goal met") : "\(day.steps)"))
            }
            if context.flag("annotations") {
                RuleMark(y: .value("Goal", Self.goal))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    .foregroundStyle(.secondary)
                    .annotation(position: .top, alignment: .leading) {
                        Text(context.text("Goal 8 000")).font(.caption2).foregroundStyle(.secondary)
                    }
            }
        }
    }

    private var minutes: some View {
        Chart {
            ForEach(Self.days, id: \.day) { day in
                AreaMark(x: .value("Day", context.text(day.day)), y: .value("Minutes", day.minutes))
                    .foregroundStyle(LinearGradient(colors: [Color.mint.opacity(0.4), Color.mint.opacity(0.02)],
                                                    startPoint: .top, endPoint: .bottom))
                    .interpolationMethod(.catmullRom)
                LineMark(x: .value("Day", context.text(day.day)), y: .value("Minutes", day.minutes))
                    .foregroundStyle(Color.mint)
                    .interpolationMethod(.catmullRom)
                    .symbol(.circle)
            }
        }
    }
}
