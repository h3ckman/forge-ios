// SPDX-License-Identifier: AGPL-3.0-only
import Charts
import SwiftUI

/// One heater's recent readings, for `TemperatureChart`: its name, color, readings in the unit
/// the page shows, and its target.
public struct TemperatureSeries: Identifiable {
    public let id: String
    public let name: Text
    public let readings: [Double]
    public let target: Double?
    public let color: Color
    public let value: Text
    public let targetLabel: Text?

    /// - Parameters:
    ///   - readings: Oldest first, one every `interval` of the chart, in the unit shown.
    ///   - target: What the heater is holding; nil or 0 when it's off. A dashed line marks it.
    ///   - color: The heater's color from the heat scale or a data series (rule 32), never the tint.
    ///   - value: The latest reading with its unit: "215 °C".
    ///   - targetLabel: The target with its unit, read after the value: "Target 215 °C".
    public init(id: String, name: Text, readings: [Double], target: Double? = nil, color: Color, value: Text,
                targetLabel: Text? = nil) {
        self.id = id
        self.name = name
        self.readings = readings
        self.target = target.flatMap { $0 > 0 ? $0 : nil }
        self.color = color
        self.value = value
        self.targetLabel = targetLabel
    }
}

/// Heaters over the last minutes, one small chart each so a degree of drift shows: the heater's
/// name and latest reading over a line of its readings, with its target dashed across. Readings
/// move in from the trailing edge as they arrive; each chart scales around its own target, so
/// the nozzle at 215 and the bed at 60 both show their wobble. Swift Charts draws it; VoiceOver
/// reads each heater as one element, its value and target, and skips the lines.
///
/// Put it in a card on the printer's page, under the status hero. Pass the readings already in
/// the unit the page shows.
public struct TemperatureChart: View {
    private let series: [TemperatureSeries]
    private let interval: Double
    @ScaledMetric(relativeTo: .body) private var chartHeight = Tokens.Size.thumbnail * 1.6

    /// - Parameter interval: Seconds between readings, which spaces them along the time axis.
    public init(_ series: [TemperatureSeries], interval: Double = 1) {
        self.series = series
        self.interval = interval
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
            ForEach(series) { heater in
                VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                    header(heater)
                    chart(heater)
                        .frame(height: chartHeight)
                        .accessibilityHidden(true)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(heater.name)
                .accessibilityValue(spoken(heater))
            }
        }
    }

    private func header(_ heater: TemperatureSeries) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: Tokens.Spacing.s) {
                name(heater)
                Spacer(minLength: Tokens.Spacing.s)
                heater.value.textRole(.number).font(.headline).rollingNumber(heater.readings.last ?? 0)
                if let targetLabel = heater.targetLabel {
                    targetLabel.textRole(.caption).font(.caption).foregroundStyle(.secondary)
                }
            }
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                name(heater)
                heater.value.textRole(.number).font(.headline).rollingNumber(heater.readings.last ?? 0)
                if let targetLabel = heater.targetLabel {
                    targetLabel.textRole(.caption).font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .lineLimit(1)
    }

    private func name(_ heater: TemperatureSeries) -> some View {
        Label {
            heater.name.textRole(.header)
        } icon: {
            Circle().fill(heater.color).frame(width: Tokens.Size.statusDot, height: Tokens.Size.statusDot)
        }
        .labelIconToTitleSpacing(Tokens.Spacing.xs)
        .font(.subheadline.weight(.semibold))
    }

    private func chart(_ heater: TemperatureSeries) -> some View {
        let count = heater.readings.count
        let domain = Self.domain(heater)
        return Chart {
            ForEach(Array(heater.readings.enumerated()), id: \.offset) { index, reading in
                AreaMark(x: .value("Time", seconds(index, count)), yStart: .value("Floor", domain.lowerBound),
                         yEnd: .value("Temperature", reading))
                    .foregroundStyle(LinearGradient(colors: [heater.color.opacity(0.24), heater.color.opacity(0)],
                                                    startPoint: .top, endPoint: .bottom))
                    .interpolationMethod(.monotone)
                LineMark(x: .value("Time", seconds(index, count)), y: .value("Temperature", reading))
                    .foregroundStyle(heater.color)
                    .lineStyle(StrokeStyle(lineWidth: StyleMetrics.chartLineWidth, lineCap: .round, lineJoin: .round))
                    .interpolationMethod(.monotone)
            }
            if let target = heater.target {
                RuleMark(y: .value("Target", target))
                    .foregroundStyle(.secondary)
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [Tokens.Spacing.xs, Tokens.Spacing.xs]))
            }
            if let last = heater.readings.last {
                PointMark(x: .value("Time", 0.0), y: .value("Temperature", last))
                    .foregroundStyle(heater.color)
                    .symbolSize(Tokens.Spacing.xxl)
            }
        }
        .chartXScale(domain: -Double(max(count - 1, 1)) * interval...0)
        .chartYScale(domain: domain)
        .chartXAxis(.hidden)
        .chartYAxis {
            AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { _ in
                AxisGridLine().foregroundStyle(.quaternary)
                AxisValueLabel().font(.caption2)
            }
        }
        .chartLegend(.hidden)
    }

    private func seconds(_ index: Int, _ count: Int) -> Double { -Double(count - 1 - index) * interval }

    /// Around the target, wide enough for every reading and at least a few degrees each way, so a
    /// heater holding steady draws a gentle line rather than a flat one or a wild one.
    private static func domain(_ heater: TemperatureSeries) -> ClosedRange<Double> {
        let values = heater.readings + (heater.target.map { [$0] } ?? [])
        let low = values.min() ?? 0
        let high = values.max() ?? 1
        let pad = max((high - low) * 0.2, 4)
        return (low - pad)...(high + pad)
    }

    private func spoken(_ heater: TemperatureSeries) -> Text {
        if let targetLabel = heater.targetLabel { return Text("\(heater.value), \(targetLabel)", bundle: .module, comment: "Temperature chart, for VoiceOver: a heater's reading and its target") }
        return heater.value
    }
}

#if DEBUG
#Preview("Temperature chart") {
    TemperatureChart([
        TemperatureSeries(id: "nozzle", name: Text(verbatim: "Nozzle"),
                          readings: (0..<60).map { 215 + 1.4 * sin(Double($0) * 0.9) }, target: 215,
                          color: HeatScale.color(at: 1), value: Text(verbatim: "215 °C"),
                          targetLabel: Text(verbatim: "Target 215 °C")),
        TemperatureSeries(id: "bed", name: Text(verbatim: "Bed"),
                          readings: (0..<60).map { 60 + 0.5 * sin(Double($0) * 0.4) }, target: 60,
                          color: HeatScale.color(at: 0.66), value: Text(verbatim: "60 °C"),
                          targetLabel: Text(verbatim: "Target 60 °C")),
    ])
    .inSurface()
    .padding()
    .background(Backdrop.groupedBackground)
}
#endif
