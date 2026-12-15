// SPDX-License-Identifier: AGPL-3.0-only
import Charts
import SwiftUI

// Metric chips and stat tiles: small rounded tiles with a value, its unit, a label and a trend,
// in a scrolling row or a grid (forge `docs/plans/polish/phase-0/gallery.md`, pattern 8). The
// chip is the small one, for a status card or a strip under a title; the tile is a solid card
// of its own with a sparkline, for a grid on a page.

/// Which way a value is going, with a few words on it ("+4 since yesterday").
public struct MetricTrend {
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
}

/// A gauge inside a chip: how full something is (a spool, a heater against its target).
public struct MetricGauge {
    public enum Style: Sendable, Hashable {
        /// A thin bar under the value.
        case linear
        /// A small dial that replaces the value, with the value in its middle.
        case circular
    }

    public var value: Double
    public var range: ClosedRange<Double>
    /// Colors along the gauge, low to high (the heat scale for a temperature); nil is the chip's tint.
    public var gradient: Gradient?
    public var style: Style

    public init(value: Double, in range: ClosedRange<Double> = 0...1, gradient: Gradient? = nil, style: Style = .linear) {
        self.value = value
        self.range = range
        self.gradient = gradient
        self.style = style
    }
}

/// A small rounded tile: a symbol and label, a value with its unit, then a trend or a gauge. It's
/// iOS's `LabeledContent` drawn by `MetricChipStyle`, with the system's accessory `Gauge` styles.
/// The value rolls in place when `rolling` changes. VoiceOver reads it as one element: the
/// label, then the value and unit, then the trend.
public struct MetricChip: View {
    private let label: Text
    private let value: Text
    private let unit: Text?
    private let systemImage: String?
    private let tint: Color?
    private let trend: MetricTrend?
    private let gauge: MetricGauge?
    private let rolling: Double?

    /// - Parameters:
    ///   - value: The value, formatted ("215", "1:12"); "—" where there's none yet.
    ///   - unit: Its unit, set smaller after it ("°C", "%").
    ///   - systemImage: A symbol before the label, in `tint`.
    ///   - rolling: The number behind `value`, so its digits roll the right way when it changes.
    public init(_ label: Text, value: Text, unit: Text? = nil, systemImage: String? = nil, tint: Color? = nil,
                trend: MetricTrend? = nil, gauge: MetricGauge? = nil, rolling: Double? = nil) {
        self.label = label
        self.value = value
        self.unit = unit
        self.systemImage = systemImage
        self.tint = tint
        self.trend = trend
        self.gauge = gauge
        self.rolling = rolling
    }

    public var body: some View {
        let circular = gauge?.style == .circular
        LabeledContent {
            if let gauge, circular {
                Gauge(value: gauge.value, in: gauge.range) { label } currentValueLabel: {
                    value.textRole(.number).font(.caption.weight(.semibold)).rollingNumber(rolling ?? gauge.value)
                }
                .gaugeStyle(.accessoryCircularCapacity)
                .tint(gauge.gradient.map { AnyShapeStyle(AngularGradient(gradient: $0, center: .center, startAngle: .degrees(-90),
                                                                         endAngle: .degrees(270))) }
                      ?? AnyShapeStyle(tint ?? .accentColor))
                .accessibilityHidden(true)
            } else {
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                    reading
                    if let gauge {
                        Gauge(value: gauge.value, in: gauge.range) { label }
                            .gaugeStyle(.accessoryLinearCapacity)
                            .tint(gauge.gradient.map { AnyShapeStyle(LinearGradient(gradient: $0, startPoint: .leading, endPoint: .trailing)) }
                                  ?? AnyShapeStyle(tint ?? .accentColor))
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
                    label.textRole(.caption).font(.caption.weight(.medium)).foregroundStyle(.secondary)
                } icon: {
                    if let systemImage {
                        Image(systemName: systemImage).foregroundStyle(tint ?? .secondary).accessibilityHidden(true)
                    }
                }
                .labelStyle(CompactLabelStyle())
                .font(.caption)
                if circular, let trend { TrendLabel(trend: trend) }
            }
        }
        .labeledContentStyle(MetricChipStyle(side: circular))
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

/// iOS's `LabeledContent`, drawn as a metric chip: a small rounded tile on the tertiary fill,
/// its label over its content, or beside it (`side`) when the content is a dial.
struct MetricChipStyle: LabeledContentStyle {
    var side = false

    func makeBody(configuration: Configuration) -> some View {
        Group {
            if side {
                HStack(spacing: Tokens.Spacing.s) {
                    configuration.label
                    configuration.content
                }
            } else {
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                    configuration.label
                    configuration.content
                }
            }
        }
        .padding(.horizontal, Tokens.Spacing.m)
        .padding(.vertical, Tokens.Spacing.s)
        .frame(minHeight: Tokens.Size.hitTarget, alignment: .leading)
        .background(.fill.tertiary, in: .rect(cornerRadius: Tokens.Radius.l))
    }
}

/// A `Label` with its icon tight against its title, on one line: chips, trends, small metadata.
struct CompactLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: Tokens.Spacing.xxs) {
            configuration.icon
            configuration.title
        }
        .lineLimit(1)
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
        .labelStyle(CompactLabelStyle())
        .font(.caption)
        .foregroundStyle(trend.tint.map(AnyShapeStyle.init) ?? AnyShapeStyle(.secondary))
    }
}

/// A solid tile for a grid on a page: a symbol and label in the tile's color, a big value with
/// its unit, a trend and a sparkline of its recent values, and a caption ("Updated 2 min ago").
/// It's iOS's `GroupBox`, its label the tile's title, drawn by `TileGroupBoxStyle`.
public struct StatTile: View {
    private let label: Text
    private let value: Text
    private let unit: Text?
    private let systemImage: String
    private let tint: Color
    private let trend: MetricTrend?
    private let history: [Double]
    private let caption: Text?
    private let rolling: Double?
    @ScaledMetric(relativeTo: .body) private var sparklineHeight = Tokens.Size.thumbnail

    /// - Parameters:
    ///   - tint: The color of what's measured (a data series or a printer role, never the tint).
    ///   - history: Recent values, oldest first, drawn as a sparkline; empty draws none.
    public init(_ label: Text, value: Text, unit: Text? = nil, systemImage: String, tint: Color, trend: MetricTrend? = nil,
                history: [Double] = [], caption: Text? = nil, rolling: Double? = nil) {
        self.label = label
        self.value = value
        self.unit = unit
        self.systemImage = systemImage
        self.tint = tint
        self.trend = trend
        self.history = history
        self.caption = caption
        self.rolling = rolling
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
                if history.count > 1 {
                    Sparkline(history, tint: tint).frame(height: sparklineHeight)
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
        .groupBoxStyle(TileGroupBoxStyle())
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

/// iOS's `GroupBox` as a solid card on the grouped background: its label over its content,
/// padded, with the card radius. The system style's fill is for a plain background; this one
/// sits on grouped pages like the sections around it.
struct TileGroupBoxStyle: GroupBoxStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            configuration.label
            configuration.content
        }
        .padding(Tokens.Spacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.xl))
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
                    .lineStyle(StrokeStyle(lineWidth: Tokens.Spacing.xxs, lineCap: .round, lineJoin: .round))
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

/// Chips in a row that scrolls sideways past the edge; at accessibility text sizes they stack
/// in a column instead (rule 44).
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
            ScrollView(.horizontal) {
                HStack(spacing: Tokens.Spacing.s) { content }
            }
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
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
                           systemImage: "flame.fill", tint: .orange,
                           gauge: MetricGauge(value: 215, in: 0...215, gradient: Gradient(colors: [.blue, .orange, .red])))
                MetricChip(Text(verbatim: "Fan"), value: Text(verbatim: "80%"), systemImage: "fan.fill", tint: .teal,
                           gauge: MetricGauge(value: 0.8, style: .circular))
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
        }
        .padding()
    }
    .background(Backdrop.groupedBackground)
}
#endif
