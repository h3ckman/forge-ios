// SPDX-License-Identifier: AGPL-3.0-only
import Charts
import SwiftUI

// Metric chips and stat tiles: small rounded tiles with a value, its unit, a label and a trend,
// in a scrolling row or a grid (forge `docs/plans/ui-overhaul/phase-0/gallery.md`, pattern 8). The
// chip is the small one, for a status card or a strip under a title; the tile is a solid card
// of its own with a chart of recent values, for a grid on a page or a card of its own.

/// Which way a value is going, with a few words on it ("+4 since yesterday"), and whether
/// that's good or bad news.
public struct MetricTrend: Sendable {
    public enum Direction: Sendable, Hashable {
        case up, down, steady

        var systemImage: String {
            switch self {
            case .up: "arrow.up.right"
            case .down: "arrow.down.right"
            case .steady: "arrow.right"
            }
        }
    }

    public var direction: Direction
    public var label: Text?
    /// The trend's color, for a direction that's good or bad news; nil keeps it secondary.
    public var tint: Color?

    public init(_ direction: Direction, _ label: Text? = nil, tint: Color? = nil) {
        self.direction = direction
        self.label = label
        self.tint = tint
    }

    /// A trend that's good news, in the success color, or not, kept secondary.
    public init(_ direction: Direction, _ label: Text, isGood: Bool) {
        self.init(direction, label, tint: isGood ? Color(Tokens.Color.Status.success) : nil)
    }
}

/// A small rounded tile: a symbol and label, a value with its unit, then a trend or a gauge. It's
/// iOS's `LabeledContent` drawn by `MetricChipLabeledContentStyle`; a gauge is the caller's own
/// `Gauge`, colored with `.tint(_:)` (a `Gradient` for a scale such as the heat scale), under the
/// value or as a dial in its place. The value rolls in place when `rolling` changes. VoiceOver
/// reads it as one element: the label, then the value and unit, then the trend.
public struct MetricChip<Meter: View>: View {
    private enum MeterPlacement { case none, underValue, inPlaceOfValue }

    private let label: Text
    private let value: Text
    private let unit: Text?
    private let systemImage: String?
    private let tint: Color?
    private let trend: MetricTrend?
    private let rolling: Double?
    private let meter: Meter
    private let placement: MeterPlacement

    /// A chip with a gauge under its value: how full something is (a spool, a heater against
    /// its target). The gauge is drawn `.accessoryLinearCapacity` unless it sets its own style,
    /// in the tint unless it sets its own: `Gauge(value: f) { Text("Nozzle") }.tint(Gradient(colors: heat))`.
    /// - Parameters:
    ///   - value: The value, formatted ("215", "1:12"); "—" where there's none yet.
    ///   - unit: Its unit, set smaller after it ("°C", "%").
    ///   - systemImage: A symbol before the label, in `tint`.
    ///   - tint: The color of what's measured, for the symbol; never the gauge's.
    ///   - rolling: The number behind `value`, so its digits roll the right way when it changes.
    public init(_ label: Text, value: Text, unit: Text? = nil, systemImage: String? = nil, tint: Color? = nil,
                rolling: Double? = nil, @ViewBuilder gauge: () -> Meter) {
        self.init(label, value: value, unit: unit, systemImage: systemImage, tint: tint, trend: nil, rolling: rolling,
                  meter: gauge(), placement: .underValue)
    }

    /// A chip with a dial in place of its value, the label and trend beside it. The dial is a
    /// `Gauge` whose current value label shows `value`, drawn `.accessoryCircularCapacity` unless
    /// it sets its own style: `Gauge(value: fan) { Text("Fan") } currentValueLabel: { Text("80%") }`.
    /// - Parameters:
    ///   - value: The value the dial shows, which VoiceOver reads.
    ///   - unit: Its unit, which VoiceOver reads after it.
    ///   - tint: The color of what's measured, for the symbol; never the dial's.
    public init(_ label: Text, value: Text, unit: Text? = nil, systemImage: String? = nil, tint: Color? = nil,
                trend: MetricTrend? = nil, rolling: Double? = nil, @ViewBuilder dial: () -> Meter) {
        self.init(label, value: value, unit: unit, systemImage: systemImage, tint: tint, trend: trend, rolling: rolling,
                  meter: dial(), placement: .inPlaceOfValue)
    }

    private init(_ label: Text, value: Text, unit: Text?, systemImage: String?, tint: Color?, trend: MetricTrend?,
                 rolling: Double?, meter: Meter, placement: MeterPlacement) {
        self.label = label
        self.value = value
        self.unit = unit
        self.systemImage = systemImage
        self.tint = tint
        self.trend = trend
        self.rolling = rolling
        self.meter = meter
        self.placement = placement
    }

    public var body: some View {
        let dial = placement == .inPlaceOfValue
        LabeledContent {
            if dial {
                meter
                    .gaugeStyle(.accessoryCircularCapacity)
                    .textRole(.number)
                    .font(.caption.weight(.semibold))
                    .rollingNumber(rolling ?? 0)
                    .accessibilityHidden(true)
            } else {
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                    reading
                    if placement == .underValue {
                        meter
                            .gaugeStyle(.accessoryLinearCapacity)
                            .labelsHidden()
                            .accessibilityHidden(true)
                    } else if let trend {
                        TrendLabel(trend: trend)
                    }
                }
            }
        } label: {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Label {
                    // The secondary label color itself: inside a labeled content's label the
                    // hierarchical `.secondary` would soften a second time (rule 41).
                    label.textRole(.caption).font(.caption.weight(.medium)).foregroundStyle(Color.secondary)
                } icon: {
                    if let systemImage {
                        Image(systemName: systemImage).foregroundStyle(tint ?? .secondary).accessibilityHidden(true)
                    }
                }
                .labelIconToTitleSpacing(Tokens.Spacing.xxs).lineLimit(1)
                .font(.caption)
                if dial, let trend { TrendLabel(trend: trend) }
            }
        }
        .labeledContentStyle(.metricChip(side: dial))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(spokenValue)
    }

    private var reading: some View {
        HStack(alignment: .firstTextBaseline, spacing: Tokens.Spacing.xxs) {
            value.textRole(.number).font(.title3.weight(.semibold)).rollingNumber(rolling ?? 0)
            if let unit { unit.textRole(.caption).font(.caption).foregroundStyle(.secondary) }
        }
        .lineLimit(1)
    }

    private var spokenValue: Text {
        var spoken = value
        if let unit { spoken = Text("\(spoken) \(unit)") }
        if let label = trend?.label { spoken = Text("\(spoken), \(label)") }
        return spoken
    }
}

public extension MetricChip where Meter == EmptyView {
    /// A chip with its value and, under it, a trend.
    /// - Parameters:
    ///   - value: The value, formatted ("215", "1:12"); "—" where there's none yet.
    ///   - unit: Its unit, set smaller after it ("°C", "%").
    ///   - systemImage: A symbol before the label, in `tint`.
    ///   - tint: The color of what's measured, for the symbol.
    ///   - rolling: The number behind `value`, so its digits roll the right way when it changes.
    init(_ label: Text, value: Text, unit: Text? = nil, systemImage: String? = nil, tint: Color? = nil,
         trend: MetricTrend? = nil, rolling: Double? = nil) {
        self.init(label, value: value, unit: unit, systemImage: systemImage, tint: tint, trend: trend, rolling: rolling,
                  meter: EmptyView(), placement: .none)
    }
}

/// A trend's arrow and words, as a `Label`.
struct TrendLabel: View {
    let trend: MetricTrend

    var body: some View {
        Label {
            trend.label?.textRole(.caption)
        } icon: {
            Image(systemName: trend.direction.systemImage).fontWeight(.semibold).accessibilityHidden(true)
        }
        .labelIconToTitleSpacing(Tokens.Spacing.xxs).lineLimit(1)
        .font(.caption)
        .foregroundStyle(trend.tint.map(AnyShapeStyle.init) ?? AnyShapeStyle(.secondary))
    }
}

/// The chart a stat tile draws of its recent values.
public enum StatChart {
    /// A line of recent values, oldest first, with a soft fill under it and a dot on the latest;
    /// fewer than two values draw none.
    case sparkline([Double])
    /// Labeled bars of recent values, oldest first: the latest in the tile's color, the rest
    /// lighter, with a dashed line at their average; none draws nothing.
    case bars([(label: String, value: Double)])
}

/// A solid tile for a grid on a page, or a card of its own: a symbol and label in the tile's
/// color, a big value with its unit, a trend, a chart of its recent values, and a caption
/// ("Updated 2 min ago"). It's iOS's `GroupBox`, its label the tile's title, drawn as a surface
/// (`CardGroupBoxStyle`).
public struct StatTile: View {
    private let label: Text
    private let value: Text
    private let unit: Text?
    private let systemImage: String
    private let tint: Color
    private let trend: MetricTrend?
    private let chart: StatChart?
    private let caption: Text?
    private let rolling: Double?
    @ScaledMetric(relativeTo: .body) private var sparklineHeight = Tokens.Size.thumbnail
    @ScaledMetric(relativeTo: .body) private var barsHeight = 72.0

    /// - Parameters:
    ///   - tint: The color of what's measured (a data series or a printer role, never the tint),
    ///     for the title and the chart.
    ///   - trend: Which way it moved; `MetricTrend(_:_:isGood:)` colors good news.
    ///   - chart: A sparkline or bars of its recent values; nil draws none.
    ///   - caption: When it was updated, or what it covers.
    ///   - rolling: The number behind `value`, so its digits roll the right way when it changes.
    public init(_ label: Text, value: Text, unit: Text? = nil, systemImage: String, tint: Color, trend: MetricTrend? = nil,
                chart: StatChart?, caption: Text? = nil, rolling: Double? = nil) {
        self.label = label
        self.value = value
        self.unit = unit
        self.systemImage = systemImage
        self.tint = tint
        self.trend = trend
        self.chart = chart
        self.caption = caption
        self.rolling = rolling
    }

    /// A tile with a sparkline of `history`, its recent values oldest first; empty draws none.
    public init(_ label: Text, value: Text, unit: Text? = nil, systemImage: String, tint: Color, trend: MetricTrend? = nil,
                history: [Double] = [], caption: Text? = nil, rolling: Double? = nil) {
        self.init(label, value: value, unit: unit, systemImage: systemImage, tint: tint, trend: trend,
                  chart: .sparkline(history), caption: caption, rolling: rolling)
    }

    public var body: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                HStack(alignment: .firstTextBaseline, spacing: Tokens.Spacing.xxs) {
                    value.textRole(.number).font(.title.weight(.semibold)).rollingNumber(rolling ?? 0)
                    if let unit { unit.textRole(.caption).font(.subheadline.weight(.medium)).foregroundStyle(.secondary) }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                if let trend { TrendLabel(trend: trend) }
                switch chart {
                case .sparkline(let values) where values.count > 1:
                    Sparkline(values, tint: tint).frame(height: sparklineHeight)
                case .bars(let bars) where !bars.isEmpty:
                    StatBars(bars: bars, tint: tint).frame(height: barsHeight)
                default:
                    EmptyView()
                }
                if let caption {
                    caption.textRole(.caption).font(.caption).foregroundStyle(.secondary)
                }
            }
        } label: {
            Label { label.textRole(.header) } icon: { Image(systemName: systemImage) }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(tint)
                .lineLimit(1)
        }
        .groupBoxStyle(.card(spacing: Tokens.Spacing.s))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(spokenValue)
    }

    private var spokenValue: Text {
        var spoken = value
        if let unit { spoken = Text("\(spoken) \(unit)") }
        if let label = trend?.label { spoken = Text("\(spoken), \(label)") }
        if let caption { spoken = Text("\(spoken). \(caption)") }
        return spoken
    }
}

/// Labeled bars, the latest in full color, with a dashed line at their average.
private struct StatBars: View {
    let bars: [(label: String, value: Double)]
    let tint: Color

    var body: some View {
        let average = bars.map(\.value).reduce(0, +) / Double(max(bars.count, 1))
        Chart {
            ForEach(Array(bars.enumerated()), id: \.offset) { index, bar in
                BarMark(x: .value("Label", bar.label), y: .value("Value", bar.value))
                    .foregroundStyle(index == bars.count - 1 ? tint : tint.opacity(0.35))
                    .cornerRadius(Tokens.Radius.s / 2)
            }
            RuleMark(y: .value("Average", average))
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [Tokens.Spacing.xs, Tokens.Spacing.xs - 1]))
                .foregroundStyle(.secondary)
        }
        .chartYAxis(.hidden)
        .chartXAxis {
            AxisMarks { _ in AxisValueLabel().font(.caption2) }
        }
        .accessibilityHidden(true)
    }
}

/// A small line of recent values, without axes, with a soft fill under it and a dot on the
/// latest value. It moves to a new value with the motion policy.
public struct Sparkline: View {
    private let values: [Double]
    private let tint: Color
    @Environment(\.forgeMotion) private var motion

    public init(_ values: [Double], tint: Color) {
        self.values = values
        self.tint = tint
    }

    public var body: some View {
        let low = values.min() ?? 0
        let high = values.max() ?? 1
        let pad = max((high - low) * 0.15, 0.5)
        Chart {
            ForEach(Array(values.enumerated()), id: \.offset) { index, value in
                AreaMark(x: .value("Sample", index), yStart: .value("Floor", low - pad), yEnd: .value("Value", value))
                    .foregroundStyle(LinearGradient(colors: [tint.opacity(0.28), tint.opacity(0)], startPoint: .top, endPoint: .bottom))
                    .interpolationMethod(.catmullRom)
                LineMark(x: .value("Sample", index), y: .value("Value", value))
                    .foregroundStyle(tint)
                    .lineStyle(StrokeStyle(lineWidth: StyleMetrics.chartLineWidth, lineCap: .round, lineJoin: .round))
                    .interpolationMethod(.catmullRom)
            }
            if let last = values.last {
                PointMark(x: .value("Sample", values.count - 1), y: .value("Value", last))
                    .foregroundStyle(tint)
                    .symbolSize(Tokens.Spacing.xxl)
            }
        }
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .chartLegend(.hidden)
        .chartYScale(domain: (low - pad)...(high + pad))
        .chartXScale(domain: 0...max(values.count - 1, 1))
        .animation(motion.resolve(.forge(duration: Tokens.Motion.Duration.slow)), value: values)
        .accessibilityHidden(true)
    }
}

/// Chips in a row; where the row doesn't fit, the chips wrap to more rows, whole; at the
/// accessibility text sizes they stack in a column (rule 44).
public struct MetricStrip<Content: View>: View {
    private let content: Content
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(@ViewBuilder content: () -> Content) { self.content = content() }

    public var body: some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                content.frame(maxWidth: .infinity, alignment: .leading)
            }
        } else {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Tokens.Spacing.s) { content }
                FlowLayout(spacing: Tokens.Spacing.s) { content }
            }
        }
    }
}

/// Chips or tiles in a grid of as many columns as fit, each at least `minimumWidth` wide at the
/// default text size; the width grows with Dynamic Type, so large text gets fewer columns.
public struct MetricGrid<Content: View>: View {
    private let content: Content
    @ScaledMetric(relativeTo: .body) private var minimumWidth = Tokens.Size.thumbnail * 3

    public init(minimumWidth: Double = Tokens.Size.thumbnail * 3, @ViewBuilder content: () -> Content) {
        self.content = content()
        _minimumWidth = ScaledMetric(wrappedValue: minimumWidth, relativeTo: .body)
    }

    public var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: minimumWidth), spacing: Tokens.Spacing.m, alignment: .top)],
                  alignment: .leading, spacing: Tokens.Spacing.m) {
            content
        }
    }
}

#if DEBUG
#Preview("Metrics") {
    ScrollView {
        VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
            MetricStrip {
                MetricChip(Text(verbatim: "Nozzle"), value: Text(verbatim: "215"), unit: Text(verbatim: "°C"),
                           systemImage: "flame.fill", tint: .orange, gauge: {
                    Gauge(value: 215, in: 0...215) { Text(verbatim: "Nozzle") }
                        .tint(Gradient(colors: [.blue, .orange, .red]))
                })
                MetricChip(Text(verbatim: "Fan"), value: Text(verbatim: "80%"), systemImage: "fan.fill", tint: .teal, dial: {
                    Gauge(value: 0.8) { Text(verbatim: "Fan") } currentValueLabel: { Text(verbatim: "80%") }
                        .tint(.teal)
                })
                MetricChip(Text(verbatim: "Speed"), value: Text(verbatim: "180"), unit: Text(verbatim: "mm/s"),
                           systemImage: "speedometer", trend: MetricTrend(.up, Text(verbatim: "+20")))
            }
            MetricGrid(minimumWidth: 160) {
                StatTile(Text(verbatim: "Filament"), value: Text(verbatim: "654"), unit: Text(verbatim: "g"),
                         systemImage: "scalemass.fill", tint: .purple, trend: MetricTrend(.up, Text(verbatim: "+12% on last week")),
                         history: [42, 118, 0, 76, 203, 151, 64], caption: Text(verbatim: "This week"))
                StatTile(Text(verbatim: "Prints"), value: Text(verbatim: "23"), systemImage: "square.stack.3d.up.fill", tint: .blue,
                         history: [2, 4, 3, 5, 3, 6], caption: Text(verbatim: "Updated now"))
            }
            StatTile(Text(verbatim: "Filament this week"), value: Text(verbatim: "654"), unit: Text(verbatim: "g"),
                     systemImage: "scalemass.fill", tint: .orange,
                     trend: MetricTrend(.up, Text(verbatim: "32% more than last week"), isGood: true),
                     chart: .bars([("M", 42), ("T", 118), ("W", 0), ("T", 76), ("F", 203), ("S", 151), ("S", 64)]),
                     caption: Text(verbatim: "Updated 2 min ago"))
        }
        .padding()
    }
    .background(Backdrop.groupedBackground)
}
#endif
