// SPDX-License-Identifier: AGPL-3.0-only
import Charts
import ForgeUI
import SwiftUI

/// The native entries in this group: iOS's own controls, as Apple ships them (`docs/gallery.md`).
enum StatusAndDataEntries {
    static let all: [GalleryEntry] = [progress, gauges, charts]

    static let progress = GalleryEntry(
        id: "native.progress", name: "Progress", summary: "How far along something is, or that it's working.",
        group: .statusAndData, layer: .native,
        variants: [Variant("linear", "Linear"), Variant("circular", "Circular"),
                   Variant("indeterminate", "Indeterminate"), Variant("timer", "Time Left")],
        states: [.full, .error],
        controls: [.toggle("value-label", "Value label", true), .toggle("live", "Advance on the stage", true), .textLength],
        rules: [22, 39, 42, 43],
        builtFrom: ["ProgressView(value:total:label:currentValueLabel:)", "ProgressView()", ".progressViewStyle(.circular)",
                    "ProgressView(timerInterval:countsDown:)"],
        usedIn: ["Printer (print progress)", "Upload to printer", "Slicing", "Finding printers"],
        whenToUse: "A bar when you know how far along it is (a print, an upload, a slice), with words for the value. A spinner in place of content that's on its way. Time Left when you know when it ends; it counts by itself.",
        whenNotToUse: "Not a spinner over the whole screen, and not one that blocks things people could still do. Not a bar that jumps backwards; if the estimate isn't known yet, show a spinner first.",
        motion: "Bars fill smoothly as the value changes and spinners turn. With Reduce Motion bars step instead of sliding; spinners still turn, because they carry meaning.",
        snippet: """
        ProgressView(value: job.progress) {
            Text("Printing tower.3mf")
        } currentValueLabel: {
            Text(job.progress, format: .percent)
        }
        """,
        stage: .inline(minHeight: 280)
    ) { context in
        ProgressStage(context: context)
    }

    static let gauges = GalleryEntry(
        id: "native.gauges", name: "Gauges", summary: "A value on its scale: temperatures, filament left.",
        group: .statusAndData, layer: .native,
        variants: [Variant("linear-capacity", "Linear Capacity"), Variant("circular", "Circular"),
                   Variant("circular-capacity", "Circular Capacity"), Variant("linear", "Accessory Linear")],
        states: [.full, .loading],
        controls: [.toggle("product-colours", "Product colours", false), .textLength],
        rules: [32, 41, 42, 43],
        builtFrom: ["Gauge(value:in:label:currentValueLabel:minimumValueLabel:maximumValueLabel:)", ".gaugeStyle(.linearCapacity)",
                    ".gaugeStyle(.accessoryCircular)", ".gaugeStyle(.accessoryCircularCapacity)", ".gaugeStyle(.accessoryLinear)"],
        usedIn: ["Printer (temperatures)", "Filament", "Widgets and the Live Activity"],
        whenToUse: "Circular for a temperature against its limit, in a printer's header or a widget. Capacity styles for how much is left: a spool, storage. Linear capacity in a list of spools.",
        whenNotToUse: "Not for progress through a task; that's a progress view. Not as decoration: every gauge shows its value in words or numbers too.",
        motion: "The fill or marker moves to a new value smoothly. With Reduce Motion it jumps.",
        snippet: """
        Gauge(value: 215, in: 0...250) {
            Text("Nozzle")
        } currentValueLabel: {
            Text("215°")
        }
        .gaugeStyle(.accessoryCircular)
        """,
        stage: .inline(minHeight: 260)
    ) { context in
        GaugeStage(context: context)
    }

    static let charts = GalleryEntry(
        id: "native.charts", name: "Charts", summary: "Temperatures and filament use over time, with Swift Charts.",
        group: .statusAndData, layer: .native,
        variants: [Variant("line", "Line"), Variant("area", "Area"), Variant("bar", "Bar")],
        states: [.full, .empty, .loading],
        controls: [.toggle("axis-labels", "Axis labels", true), .textLength],
        rules: [22, 32, 41, 42],
        builtFrom: ["Chart", "LineMark", "AreaMark", "BarMark", "RuleMark", ".foregroundStyle(by:)", ".lineStyle(by:)",
                    ".chartXAxisLabel", ".chartYAxisLabel"],
        usedIn: ["Printer (temperature history)", "Statistics"],
        whenToUse: "Line for a value over time (nozzle and bed temperatures), area for one series with its target, bar for amounts per day or per printer.",
        whenNotToUse: "Not for a single current value; that's a gauge or a label. Not with more than a few series: split it. Never tell series apart by colour alone.",
        motion: "Marks grow into place when data first arrives and move to new values. With Reduce Motion they appear at once.",
        snippet: """
        Chart(history) { sample in
            LineMark(x: .value("Minute", sample.minute),
                     y: .value("°C", sample.celsius))
                .foregroundStyle(by: .value("Sensor", sample.sensor))
                .lineStyle(by: .value("Sensor", sample.sensor))
        }
        """,
        stage: .inline(minHeight: 340)
    ) { context in
        ChartStage(context: context)
    }
}

// MARK: - Progress

private struct ProgressStage: View {
    let context: EntryContext
    @Environment(\.isGalleryThumbnail) private var isThumbnail
    @State private var printed = 0.42
    @State private var uploaded = 12.4
    @State private var start = Date.now.addingTimeInterval(-52 * 60)

    private static let uploadTotal = 18.0

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xl) {
            switch context.variant {
            case "circular": circular
            case "indeterminate": indeterminate
            case "timer": timer
            default: linear
            }
            if context.state == .error { failure }
        }
        .frame(maxWidth: 440)
        .task(id: isLive) {
            guard isLive else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(150))
                printed = printed >= 1 ? 0 : min(1, printed + 0.003)
                uploaded = uploaded >= Self.uploadTotal ? 0 : min(Self.uploadTotal, uploaded + 0.08)
            }
        }
    }

    private var isLive: Bool { !isThumbnail && context.flag("live") && context.state == .full }
    private var showsValue: Bool { context.flag("value-label") }

    @ViewBuilder private var linear: some View {
        ProgressView(value: printed) {
            Text(context.text("Printing tower.3mf"))
        } currentValueLabel: {
            if showsValue {
                Text(context.text("\(printed.formatted(.percent.precision(.fractionLength(0)))) · Layer \(Int(printed * 200)) of 200"))
            }
        }
        .accessibilityIdentifier(context.id("print"))
        ProgressView(value: uploaded, total: Self.uploadTotal) {
            Text(context.text("Uploading to Ender 3 Pro"))
        } currentValueLabel: {
            if showsValue {
                Text(context.text("\(uploaded.formatted(.number.precision(.fractionLength(1)))) of 18 MB"))
            }
        }
        .accessibilityIdentifier(context.id("upload"))
    }

    @ViewBuilder private var circular: some View {
        HStack(alignment: .top, spacing: Tokens.Spacing.xxl) {
            ProgressView {
                Text(context.text("Connecting"))
            }
            .progressViewStyle(.circular)
            .accessibilityIdentifier(context.id("spinner"))
            ProgressView(value: printed) {
                Text(context.text("Slicing"))
            } currentValueLabel: {
                if showsValue { Text(printed, format: .percent.precision(.fractionLength(0))) }
            }
            .progressViewStyle(.circular)
            .accessibilityIdentifier(context.id("circular"))
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder private var indeterminate: some View {
        LabeledContent {
            ProgressView()
        } label: {
            Text(context.text("Looking for printers…"))
        }
        .accessibilityIdentifier(context.id("finding"))
        ProgressView(context.text("Slicing Benchy…"))
            .frame(maxWidth: .infinity)
        ProgressView()
            .controlSize(.large)
            .frame(maxWidth: .infinity)
            .accessibilityLabel(Text(context.text("Loading models")))
    }

    @ViewBuilder private var timer: some View {
        let end = start.addingTimeInterval(124 * 60)
        if isThumbnail {
            ProgressView(value: 52, total: 124) {
                Text(context.text("Time left"))
            } currentValueLabel: {
                if showsValue { Text("1:12:00") }
            }
        } else {
            ProgressView(timerInterval: start...end, countsDown: true) {
                Text(context.text("Time left"))
            } currentValueLabel: {
                if showsValue {
                    Text(timerInterval: start...end, countsDown: true)
                }
            }
            .accessibilityIdentifier(context.id("timer"))
        }
        Text(context.text("Ends at \(end.formatted(date: .omitted, time: .shortened))"))
            .font(.footnote)
            .foregroundStyle(.secondary)
    }

    private var failure: some View {
        HStack(spacing: Tokens.Spacing.s) {
            Label(context.text("Upload stopped: the printer went offline."), systemImage: "exclamationmark.triangle.fill")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Spacer(minLength: Tokens.Spacing.s)
            Button(context.text("Retry")) {
                printed = 0
                uploaded = 0
            }
            .buttonStyle(.bordered)
            .accessibilityIdentifier(context.id("retry"))
        }
    }
}

// MARK: - Gauges

private struct GaugeStage: View {
    let context: EntryContext

    var body: some View {
        Group {
            switch context.variant {
            case "circular": circular
            case "circular-capacity": circularCapacity
            case "linear": accessoryLinear
            default: linearCapacity
            }
        }
        .frame(maxWidth: 440)
        .redacted(reason: context.state == .loading ? .placeholder : [])
    }

    private var productColours: Bool { context.flag("product-colours") }
    private static let heat = Gradient(colors: Tokens.Brand.Temperature.all.map(Color.init))
    private static let spools = Array(Samples.filaments.prefix(4))

    private var linearCapacity: some View {
        VStack(spacing: Tokens.Spacing.l) {
            ForEach(Self.spools) { filament in
                Gauge(value: filament.remaining) {
                    Text(context.text(filament.name))
                } currentValueLabel: {
                    Text(context.text("\(filament.material) · \(filament.remaining.formatted(.percent.precision(.fractionLength(0)))) left"))
                }
                .gaugeStyle(.linearCapacity)
                .productTint(productColours ? filament.color : nil)
                .accessibilityIdentifier(context.id("spool.\(filament.id)"))
            }
        }
    }

    private var circular: some View {
        HStack(spacing: Tokens.Spacing.xxl) {
            temperature(context.text("Nozzle"), value: 215, limit: 250, id: "nozzle")
            temperature(context.text("Bed"), value: 60, limit: 110, id: "bed")
            temperature(context.text("Chamber"), value: 38, limit: 60, id: "chamber")
        }
    }

    private func temperature(_ name: String, value: Double, limit: Double, id: String) -> some View {
        VStack(spacing: Tokens.Spacing.xs) {
            Gauge(value: value, in: 0...limit) {
                Text(name)
            } currentValueLabel: {
                Text("\(Int(value))°")
            } minimumValueLabel: {
                Text("0")
            } maximumValueLabel: {
                Text("\(Int(limit))")
            }
            .gaugeStyle(.accessoryCircular)
            .productTint(productColours ? Self.heat : nil)
            .accessibilityValue(Text("\(ListSamples.celsius(Int(value))) of \(ListSamples.celsius(Int(limit)))"))
            .accessibilityIdentifier(context.id(id))
            Text(name)
                .font(.caption)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
        }
    }

    private var circularCapacity: some View {
        HStack(spacing: Tokens.Spacing.xl) {
            ForEach(Self.spools) { filament in
                VStack(spacing: Tokens.Spacing.xs) {
                    Gauge(value: filament.remaining) {
                        Text(context.text(filament.name))
                    } currentValueLabel: {
                        Text(filament.remaining, format: .percent.precision(.fractionLength(0)))
                    }
                    .gaugeStyle(.accessoryCircularCapacity)
                    .productTint(productColours ? filament.color : nil)
                    .accessibilityIdentifier(context.id("ring.\(filament.id)"))
                    Text(context.text(filament.material))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
            }
        }
    }

    private var accessoryLinear: some View {
        VStack(spacing: Tokens.Spacing.xl) {
            linearTemperature(context.text("Nozzle"), value: 215, limit: 250, id: "nozzle")
            linearTemperature(context.text("Bed"), value: 60, limit: 110, id: "bed")
        }
    }

    private func linearTemperature(_ name: String, value: Double, limit: Double, id: String) -> some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
            LabeledContent(name, value: ListSamples.celsius(Int(value)))
                .accessibilityHidden(true)
            Gauge(value: value, in: 0...limit) {
                Text(name)
            } currentValueLabel: {
                Text("\(Int(value))°")
            } minimumValueLabel: {
                Text("0")
            } maximumValueLabel: {
                Text("\(Int(limit))")
            }
            .gaugeStyle(.accessoryLinear)
            .productTint(productColours ? Self.heat : nil)
            .accessibilityValue(Text("\(ListSamples.celsius(Int(value))) of \(ListSamples.celsius(Int(limit)))"))
            .accessibilityIdentifier(context.id(id))
        }
    }
}

// MARK: - Charts

private struct ChartStage: View {
    let context: EntryContext

    private struct Reading: Identifiable {
        var id: String { "\(sensor)-\(minute)" }
        let sensor: String
        let minute: Int
        let celsius: Double
    }

    var body: some View {
        GroupBox {
            Group {
                switch context.state {
                case .empty:
                    ContentUnavailableView {
                        Label(context.text(ListsEmpty.temperatures.title), systemImage: ListsEmpty.temperatures.systemImage)
                    } description: {
                        Text(context.text(ListsEmpty.temperatures.description))
                    }
                case .loading:
                    ProgressView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .accessibilityLabel(Text(context.text("Loading temperatures")))
                default:
                    chart
                }
            }
            .frame(height: 220)
        } label: {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(title)
                Text(subtitle).font(.footnote).foregroundStyle(.secondary).fontWeight(.regular)
            }
        }
        .frame(maxWidth: 560)
        .accessibilityIdentifier(context.id("chart"))
    }

    private var title: String {
        switch context.variant {
        case "area": context.text("Nozzle")
        case "bar": context.text("Filament used")
        default: context.text("Temperature")
        }
    }

    private var subtitle: String {
        context.variant == "bar" ? context.text("This week") : context.text("Last 30 minutes")
    }

    private var axisLabels: Bool { context.flag("axis-labels") }
    private var nozzle: String { context.text("Nozzle") }
    private var bed: String { context.text("Bed") }
    private var hot: Color { Color(Tokens.Brand.Temperature.stop4) }
    private var warm: Color { Color(Tokens.Brand.Temperature.stop2) }

    private var readings: [Reading] {
        Samples.nozzleHistory.map { Reading(sensor: nozzle, minute: $0.minute, celsius: $0.celsius) }
            + Samples.bedHistory.map { Reading(sensor: bed, minute: $0.minute, celsius: $0.celsius) }
    }

    @ViewBuilder private var chart: some View {
        switch context.variant {
        case "area": areaChart
        case "bar": barChart
        default: lineChart
        }
    }

    private var lineChart: some View {
        Chart(readings) { reading in
            LineMark(x: .value("Minute", reading.minute), y: .value("Temperature", reading.celsius))
                .foregroundStyle(by: .value("Sensor", reading.sensor))
                .lineStyle(by: .value("Sensor", reading.sensor))
                .interpolationMethod(.monotone)
        }
        .chartForegroundStyleScale([nozzle: hot, bed: warm])
        .chartLineStyleScale([nozzle: StrokeStyle(lineWidth: 2), bed: StrokeStyle(lineWidth: 2, dash: [5, 3])])
        .chartYScale(domain: 0...250)
        .chartXScale(domain: 0...29)
        .modifier(AxisLabels(shown: axisLabels, x: context.text("Minutes"), y: "°C"))
    }

    private var areaChart: some View {
        Chart {
            ForEach(Samples.nozzleHistory, id: \.minute) { sample in
                AreaMark(x: .value("Minute", sample.minute), y: .value("Temperature", sample.celsius))
                    .foregroundStyle(LinearGradient(colors: [hot.opacity(0.45), hot.opacity(0.05)], startPoint: .top, endPoint: .bottom))
                    .interpolationMethod(.monotone)
                LineMark(x: .value("Minute", sample.minute), y: .value("Temperature", sample.celsius))
                    .foregroundStyle(hot)
                    .interpolationMethod(.monotone)
            }
            RuleMark(y: .value("Target", 215))
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                .foregroundStyle(.secondary)
                .annotation(position: .bottom, alignment: .leading) {
                    Text(context.text("Target \(ListSamples.celsius(215))"))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
        }
        .chartYScale(domain: 0...250)
        .chartXScale(domain: 0...29)
        .modifier(AxisLabels(shown: axisLabels, x: context.text("Minutes"), y: "°C"))
    }

    private var barChart: some View {
        let average = Double(Samples.gramsPerDay.map(\.grams).reduce(0, +)) / Double(Samples.gramsPerDay.count)
        return Chart {
            ForEach(Samples.gramsPerDay, id: \.day) { day in
                BarMark(x: .value("Day", context.text(day.day)), y: .value("Grams", day.grams))
                    .accessibilityLabel(Text(context.text(day.day)))
                    .accessibilityValue(Text("\(day.grams) g"))
            }
            RuleMark(y: .value("Average", average))
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                .foregroundStyle(.secondary)
                .annotation(position: .top, alignment: .trailing) {
                    Text(context.text("Average \(Int(average)) g"))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
        }
        .modifier(AxisLabels(shown: axisLabels, x: context.text("Day"), y: context.text("Grams")))
    }
}

extension View {
    /// A product colour (rule 32) when one is given; otherwise the Gallery's theme tint stays.
    @ViewBuilder fileprivate func productTint(_ style: (some ShapeStyle)?) -> some View {
        if let style { tint(style) } else { self }
    }
}

private struct AxisLabels: ViewModifier {
    let shown: Bool
    let x: String
    let y: String

    func body(content: Content) -> some View {
        if shown {
            content
                .chartXAxisLabel(x, alignment: .center)
                .chartYAxisLabel(y)
        } else {
            content
        }
    }
}
