// SPDX-License-Identifier: AGPL-3.0-only
import Charts
import ForgeUI
import SwiftUI

/// The native entries in this group: iOS's own controls, as Apple ships them (`docs/gallery.md`).
enum StatusAndDataEntries {
    static let all: [GalleryEntry] = [progress, gauges, charts, timers, numberFormats]

    static let progress = GalleryEntry(
        id: "native.progress", name: "Progress", summary: "How far along something is, or that it's working.",
        group: .statusAndData, layer: .native,
        variants: [Variant("linear", "Linear"), Variant("circular", "Circular"),
                   Variant("indeterminate", "Indeterminate"), Variant("timer", "Time Left"),
                   Variant("outcomes", "Paused, Failed and Done"), Variant("steps", "Steps")],
        states: [.full, .loading, .error],
        controls: [.toggle("value-label", "Value label", true), .toggle("live", "Advance on the stage", true), .textLength],
        rules: [22, 39, 42, 43],
        builtFrom: ["ProgressView(value:total:label:currentValueLabel:)", "ProgressView()", ".progressViewStyle(.circular)",
                    "ProgressView(timerInterval:countsDown:)", "ProgressView(value: nil)"],
        usedIn: ["Printer (print progress)", "Upload to printer", "Slicing", "Finding printers", "Add Printer"],
        whenToUse: "A bar when you know how far along it is (a print, an upload, a slice), with words for the value. A spinner in place of content that's on its way. Time Left when you know when it ends; it counts by itself. Steps for a task in a few known stages.",
        whenNotToUse: "Not a spinner over the whole screen, and not one that blocks things people could still do. Not a bar that jumps backwards; until the estimate is known, show a spinner in its place. Never show paused or failed by color alone: say it.",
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
                   Variant("circular-capacity", "Circular Capacity"), Variant("linear", "Accessory Linear"),
                   Variant("levels", "Empty, Full and Over")],
        states: [.full, .loading, .error],
        controls: [.toggle("product-colours", "Product colors", false), .textLength],
        rules: [22, 32, 41, 42, 43],
        builtFrom: ["Gauge(value:in:label:currentValueLabel:minimumValueLabel:maximumValueLabel:)", ".gaugeStyle(.linearCapacity)",
                    ".gaugeStyle(.accessoryCircular)", ".gaugeStyle(.accessoryCircularCapacity)", ".gaugeStyle(.accessoryLinear)"],
        usedIn: ["Printer (temperatures)", "Filament", "Widgets and the Live Activity"],
        whenToUse: "Circular for a temperature against its limit, in a printer's header or a widget. Capacity styles for how much is left: a spool, storage. Linear capacity in a list of spools.",
        whenNotToUse: "Not for progress through a task; that's a progress view. Not as decoration: every gauge shows its value in words or numbers too. A gauge stops at its ends, so a value past the limit needs words that say so.",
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
        variants: [Variant("line", "Line"), Variant("area", "Area"), Variant("bar", "Bar"), Variant("selection", "With a Selection"),
                   Variant("points", "Points"), Variant("donut", "Donut")],
        states: [.full, .empty, .loading, .error],
        controls: [.toggle("axis-labels", "Axis labels", true), .textLength],
        rules: [22, 32, 41, 42],
        builtFrom: ["Chart", "LineMark", "AreaMark", "BarMark", "PointMark", "SectorMark", "RuleMark", ".foregroundStyle(by:)",
                    ".lineStyle(by:)", ".symbol(by:)", ".chartXSelection(value:)", ".chartBackground", ".chartXAxisLabel",
                    ".chartYAxisLabel"],
        usedIn: ["Printer (temperature history)", "Statistics", "Slice preview (layer times)"],
        whenToUse: "Line for a value over time (nozzle and bed temperatures), area for one series with its target, bar for amounts per day, points for many separate values (each layer's time), a donut for parts of a whole (filament by material). Add a selection where people read exact values.",
        whenNotToUse: "Not for a single current value; that's a gauge or a label. Not with more than a few series: split it. Never tell series apart by color alone. A donut for five parts at most.",
        motion: "Marks grow into place when data first arrives and move to new values; the selection rule follows the finger. With Reduce Motion they appear at once.",
        snippet: """
        Chart(history) { sample in
            LineMark(x: .value("Minute", sample.minute),
                     y: .value("°C", sample.celsius))
                .foregroundStyle(by: .value("Sensor", sample.sensor))
                .lineStyle(by: .value("Sensor", sample.sensor))
        }
        .chartXSelection(value: $selectedMinute)
        """,
        stage: .inline(minHeight: 340)
    ) { context in
        ChartStage(context: context)
    }

    static let timers = GalleryEntry(
        id: "native.timers", name: "Timers and dates", summary: "Times that count by themselves, and dates in words.",
        group: .statusAndData, layer: .native,
        variants: [Variant("countdown", "Time Left"), Variant("relative", "Relative"), Variant("timeline", "TimelineView"),
                   Variant("dates", "Dates and Times")],
        states: [.full],
        controls: [.textLength],
        rules: [9, 39, 43],
        builtFrom: ["Text(timerInterval:countsDown:)", "Text(_:format: .timer(countingDownIn:))", "Text(_:style: .relative)",
                    "Text(_:style: .offset)", "Text(_:format: .reference(to:))", "TimelineView(.periodic(from:by:))",
                    "Text(_:style: .date)", "Text(_:format: .dateTime)", "Text(_:)  (a date range)"],
        usedIn: ["Printer (time left, finished at)", "Live Activity", "Print history", "Widgets"],
        whenToUse: "Text that counts by itself for a print's time left or time since it started: the system updates it, even in widgets and the Live Activity, without a timer of ours. TimelineView for anything else drawn from the clock. Dates formatted for the person's locale.",
        whenNotToUse: "Not a timer of our own that updates state every second, and not seconds ticking where minutes are enough. Never a date typed as a string.",
        motion: "Digits change in place; there's no animation to reduce.",
        snippet: """
        Text(timerInterval: start...end, countsDown: true)
        Text(finished, style: .relative)
        """,
        stage: .inline(minHeight: 300)
    ) { context in
        TimersStage(context: context)
    }

    static let numberFormats = GalleryEntry(
        id: "native.number-formats", name: "Number formats", summary: "Temperatures, lengths, weights and times, formatted for the reader.",
        group: .statusAndData, layer: .native,
        variants: [Variant("temperature", "Temperatures"), Variant("length", "Lengths"), Variant("mass", "Weights"),
                   Variant("percent", "Percentages"), Variant("duration", "Durations")],
        states: [.full],
        controls: [.choice("locale", "Region", ["This device", "English (US)", "German", "Arabic (Egypt)"]), .textLength],
        rules: [35, 42, 44],
        builtFrom: ["Measurement", "UnitTemperature", "UnitLength", "UnitMass", ".measurement(width:usage:numberFormatStyle:)",
                    ".percent", "Duration", "Duration.UnitsFormatStyle", "Duration.TimeFormatStyle", "Text(_:format:)",
                    "\\.locale"],
        usedIn: ["Printer (temperatures)", "Slice summary (grams, time, length)", "Filament", "Print history"],
        whenToUse: "Every number a person reads. Keep the value with its unit (a Measurement, a Duration) and format it in the view, so the locale picks the decimal mark, digits and, where you allow it, the unit.",
        whenNotToUse: "Never build a number into a string by hand (\"\\(value) °C\"). Keep slicer units as they are (millimeters, °C) where people compare them with their printer; convert only where the reader's own units help.",
        motion: "None.",
        snippet: """
        Text(Measurement(value: 215, unit: UnitTemperature.celsius),
             format: .measurement(width: .abbreviated, usage: .asProvided))
        Text(Duration.seconds(4_320), format: .units(allowed: [.hours, .minutes]))
        """,
        stage: .screen
    ) { context in
        NumberFormatsStage(context: context)
    }
}

// MARK: - Progress

private struct ProgressStage: View {
    let context: EntryContext
    @Environment(\.isGalleryThumbnail) private var isThumbnail
    @Environment(\.isGallerySnapshot) private var isSnapshot
    @State private var printed = 0.42
    @State private var uploaded = 12.4
    @State private var start = Date.now.addingTimeInterval(-52 * 60)
    @State private var resumed = false

    private static let uploadTotal = 18.0

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xl) {
            switch context.variant {
            case "circular": circular
            case "indeterminate": indeterminate
            case "timer": timer
            case "outcomes": outcomes
            case "steps": steps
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

    private var isLive: Bool { !isThumbnail && !isSnapshot && context.flag("live") && context.state == .full }
    private var showsValue: Bool { context.flag("value-label") }
    /// Until the estimate is known, the bar is a spinner in the same place (rule 22).
    private var waiting: Bool { context.state == .loading }

    @ViewBuilder private var linear: some View {
        ProgressView(value: waiting ? nil : printed) {
            Text(context.text("Printing tower.3mf"))
        } currentValueLabel: {
            if waiting {
                Text(context.text("Waiting for the first layer…"))
            } else if showsValue {
                Text(context.text("\(printed.formatted(.percent.precision(.fractionLength(0)))) · Layer \(Int(printed * 200)) of 200"))
            }
        }
        .accessibilityIdentifier(context.id("print"))
        ProgressView(value: waiting ? nil : uploaded, total: Self.uploadTotal) {
            Text(context.text("Uploading to Ender 3 Pro"))
        } currentValueLabel: {
            if waiting {
                Text(context.text("Preparing the file…"))
            } else if showsValue {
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
            ProgressView(value: waiting ? nil : printed) {
                Text(context.text("Slicing"))
            } currentValueLabel: {
                if showsValue, !waiting { Text(printed, format: .percent.precision(.fractionLength(0))) }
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
        if waiting {
            LabeledContent {
                ProgressView()
            } label: {
                Text(context.text("Time left"))
                Text(context.text("Estimating…"))
            }
        } else if isThumbnail || isSnapshot {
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

    /// Each outcome says what it is in words and a symbol, never by the bar's color (rule 42).
    @ViewBuilder private var outcomes: some View {
        job(context.text("tower.3mf on Ender 3 Pro"), value: waiting ? nil : printed,
            status: context.text("Printing · \(printed.formatted(.percent.precision(.fractionLength(0))))"), symbol: "printer.fill")
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            job(context.text("cable-clip.gcode on Desk P1S"), value: waiting ? nil : 0.77,
                status: resumed ? context.text("Printing · 77 %") : context.text("Paused at 77 % · filament change"),
                symbol: resumed ? "printer.fill" : "pause.circle.fill")
            Button(resumed ? context.text("Pause") : context.text("Resume"),
                   systemImage: resumed ? "pause.fill" : "play.fill") { resumed.toggle() }
                .buttonStyle(.bordered)
                .accessibilityIdentifier(context.id("resume"))
        }
        job(context.text("Spiral vase on Studio MK4"), value: waiting ? nil : 0.41,
            status: context.text("Failed at layer 82: the filament ran out"), symbol: "xmark.octagon.fill")
        job(context.text("Benchy on Ender 3 Pro"), value: waiting ? nil : 1,
            status: context.text("Done in \(ListSamples.duration(52))"), symbol: "checkmark.circle.fill")
    }

    private func job(_ title: String, value: Double?, status: String, symbol: String) -> some View {
        ProgressView(value: value) {
            Text(title)
        } currentValueLabel: {
            if showsValue {
                Label(waiting ? context.text("Waiting…") : status, systemImage: symbol)
            }
        }
    }

    @ViewBuilder private var steps: some View {
        ProgressView(value: waiting ? nil : 3, total: 5) {
            Text(context.text("Slicing Benchy"))
        } currentValueLabel: {
            if showsValue {
                Text(waiting ? context.text("Starting…") : context.text("Step 3 of 5 · Generating supports"))
            }
        }
        .accessibilityIdentifier(context.id("steps"))
        VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
            ForEach(Array(["Loading the model", "Slicing layers", "Generating supports", "Planning paths", "Writing G-code"].enumerated()),
                    id: \.offset) { index, step in
                Label(context.text(step), systemImage: index < 2 ? "checkmark.circle.fill" : index == 2 ? "circle.dotted" : "circle")
                    .foregroundStyle(index <= 2 ? .primary : .secondary)
                    .font(.subheadline)
            }
        }
        .redacted(reason: waiting ? .placeholder : [])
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
    @State private var retrying = false

    var body: some View {
        VStack(spacing: Tokens.Spacing.xl) {
            Group {
                switch context.variant {
                case "circular": circular
                case "circular-capacity": circularCapacity
                case "linear": accessoryLinear
                case "levels": levels
                default: linearCapacity
                }
            }
            .redacted(reason: context.state == .loading || retrying ? .placeholder : [])
            if context.state == .error, !retrying { failure }
        }
        .frame(maxWidth: 440)
        .task(id: retrying) {
            guard retrying else { return }
            try? await Task.sleep(for: .seconds(1.2))
            retrying = false
        }
    }

    private var productColors: Bool { context.flag("product-colours") }
    private static let heat = Gradient(colors: Tokens.Brand.Temperature.all.map(Color.init))
    private static let spools = Array(Samples.filaments.prefix(4))
    /// With no reading, a gauge rests at its start and its value says it's unknown.
    private var known: Bool { context.state != .error || retrying }

    private var failure: some View {
        HStack(spacing: Tokens.Spacing.s) {
            Label(context.text("The printer stopped reporting temperatures."), systemImage: "thermometer.medium.slash")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Spacer(minLength: Tokens.Spacing.s)
            Button(context.text("Retry")) { retrying = true }
                .buttonStyle(.bordered)
                .accessibilityIdentifier(context.id("retry"))
        }
    }

    private func reading(_ value: Double) -> Double { known ? value : 0 }

    private var linearCapacity: some View {
        VStack(spacing: Tokens.Spacing.l) {
            ForEach(Self.spools) { filament in
                Gauge(value: reading(filament.remaining)) {
                    Text(context.text(filament.name))
                } currentValueLabel: {
                    Text(known ? context.text("\(filament.material) · \(filament.remaining.formatted(.percent.precision(.fractionLength(0)))) left")
                         : context.text("\(filament.material) · Unknown"))
                }
                .gaugeStyle(.linearCapacity)
                .productTint(productColors ? filament.color : nil)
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
            Gauge(value: reading(value), in: 0...limit) {
                Text(name)
            } currentValueLabel: {
                Text(known ? "\(Int(value))°" : "—")
            } minimumValueLabel: {
                Text("0")
            } maximumValueLabel: {
                Text("\(Int(limit))")
            }
            .gaugeStyle(.accessoryCircular)
            .productTint(productColors ? Self.heat : nil)
            .accessibilityValue(Text(known ? "\(ListSamples.celsius(Int(value))) of \(ListSamples.celsius(Int(limit)))" : context.text("Unknown")))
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
                capacityRing(filament.remaining, label: context.text(filament.name), caption: context.text(filament.material),
                             color: filament.color, id: "ring.\(filament.id)")
            }
        }
    }

    private func capacityRing(_ value: Double, label: String, caption: String, color: Color, id: String) -> some View {
        VStack(spacing: Tokens.Spacing.xs) {
            Gauge(value: reading(value)) {
                Text(label)
            } currentValueLabel: {
                Text(known ? value.formatted(.percent.precision(.fractionLength(0))) : "—")
            }
            .gaugeStyle(.accessoryCircularCapacity)
            .productTint(productColors ? color : nil)
            .accessibilityIdentifier(context.id(id))
            Text(caption)
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .accessibilityHidden(true)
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
            LabeledContent(name, value: known ? ListSamples.celsius(Int(value)) : "—")
                .accessibilityHidden(true)
            Gauge(value: reading(value), in: 0...limit) {
                Text(name)
            } currentValueLabel: {
                Text(known ? "\(Int(value))°" : "—")
            } minimumValueLabel: {
                Text("0")
            } maximumValueLabel: {
                Text("\(Int(limit))")
            }
            .gaugeStyle(.accessoryLinear)
            .productTint(productColors ? Self.heat : nil)
            .accessibilityValue(Text(known ? "\(ListSamples.celsius(Int(value))) of \(ListSamples.celsius(Int(limit)))" : context.text("Unknown")))
            .accessibilityIdentifier(context.id(id))
        }
    }

    /// The ends of the scale: an empty spool, a full one, and a value past the limit, which the
    /// gauge can't show beyond its end, so the words say it.
    private var levels: some View {
        let over = 268.0
        let limit = 250.0
        return VStack(spacing: Tokens.Spacing.xl) {
            HStack(alignment: .top, spacing: Tokens.Spacing.xl) {
                capacityRing(0, label: context.text("Paper White"), caption: context.text("Empty"), color: .gray, id: "empty")
                capacityRing(1, label: context.text("Glacier Blue"), caption: context.text("Full"), color: .cyan, id: "full")
                VStack(spacing: Tokens.Spacing.xs) {
                    Gauge(value: reading(min(over, limit)), in: 0...limit) {
                        Text(context.text("Nozzle"))
                    } currentValueLabel: {
                        Text(known ? "\(Int(over))°" : "—")
                    }
                    .gaugeStyle(.accessoryCircular)
                    .productTint(productColors ? Self.heat : nil)
                    .accessibilityValue(Text(known ? context.text("\(ListSamples.celsius(Int(over))), \(Int(over - limit))° over the limit") : context.text("Unknown")))
                    .accessibilityIdentifier(context.id("over"))
                    Text(context.text("Over"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
            }
            if known {
                Label(context.text("Nozzle at \(ListSamples.celsius(Int(over))), \(Int(over - limit))° over its limit. Heating stopped."),
                      systemImage: "exclamationmark.triangle.fill")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Gauge(value: reading(0)) {
                Text(context.text("Paper White"))
            } currentValueLabel: {
                Text(known ? context.text("Empty: load a new spool") : context.text("Unknown"))
            }
            .gaugeStyle(.linearCapacity)
        }
    }
}

// MARK: - Charts

private struct ChartStage: View {
    let context: EntryContext
    @State private var selectedMinute: Int? = 20
    @State private var retrying = false

    private struct Reading: Identifiable {
        var id: String { "\(sensor)-\(minute)" }
        let sensor: String
        let minute: Int
        let celsius: Double
    }

    private struct LayerTime: Identifiable {
        var id: Int { layer }
        let layer: Int
        let seconds: Double
        let part: String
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
                    } actions: {
                        Button(context.text(ListsEmpty.temperatures.action)) {}
                            .buttonStyle(.bordered)
                            .accessibilityIdentifier(context.id("empty-action"))
                    }
                case .loading:
                    spinner
                case .error where retrying:
                    spinner
                case .error:
                    ContentUnavailableView {
                        Label(context.text("Couldn't load the history"), systemImage: "exclamationmark.triangle")
                    } description: {
                        Text(context.text("The printer didn't answer."))
                    } actions: {
                        Button(context.text("Retry")) { retrying = true }
                            .buttonStyle(.bordered)
                            .accessibilityIdentifier(context.id("retry"))
                    }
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
        .task(id: retrying) {
            guard retrying else { return }
            try? await Task.sleep(for: .seconds(1.2))
            retrying = false
        }
    }

    private var spinner: some View {
        ProgressView()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityLabel(Text(context.text("Loading temperatures")))
    }

    private var title: String {
        switch context.variant {
        case "area", "selection": context.text("Nozzle")
        case "bar": context.text("Filament used")
        case "points": context.text("Layer times")
        case "donut": context.text("Filament by material")
        default: context.text("Temperature")
        }
    }

    private var subtitle: String {
        switch context.variant {
        case "bar": context.text("This week")
        case "points": context.text("tower.3mf, 200 layers")
        case "donut": context.text("This month")
        case "selection":
            if let selectedMinute, let sample = Samples.nozzleHistory.first(where: { $0.minute == selectedMinute }) {
                context.text("Minute \(selectedMinute): \(ListSamples.celsius(Int(sample.celsius.rounded())))")
            } else {
                context.text("Touch the chart to read a value")
            }
        default: context.text("Last 30 minutes")
        }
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
        case "selection": selectionChart
        case "points": pointsChart
        case "donut": donutChart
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

    /// Touch and drag to read a value: a rule follows the finger with the value beside it.
    private var selectionChart: some View {
        Chart {
            ForEach(Samples.nozzleHistory, id: \.minute) { sample in
                LineMark(x: .value("Minute", sample.minute), y: .value("Temperature", sample.celsius))
                    .foregroundStyle(hot)
                    .interpolationMethod(.monotone)
            }
            if let selectedMinute, let sample = Samples.nozzleHistory.first(where: { $0.minute == selectedMinute }) {
                RuleMark(x: .value("Minute", selectedMinute))
                    .foregroundStyle(.secondary)
                    .lineStyle(StrokeStyle(lineWidth: 1))
                    .annotation(position: .top, spacing: Tokens.Spacing.xs,
                                overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                        Text(ListSamples.celsius(Int(sample.celsius.rounded())))
                            .font(.caption.weight(.semibold).monospacedDigit())
                            .padding(.horizontal, Tokens.Spacing.s)
                            .padding(.vertical, Tokens.Spacing.xxs)
                            .background(.fill.secondary, in: .capsule)
                    }
                PointMark(x: .value("Minute", selectedMinute), y: .value("Temperature", sample.celsius))
                    .foregroundStyle(hot)
                    .symbolSize(80)
            }
        }
        .chartXSelection(value: $selectedMinute)
        .chartYScale(domain: 0...250)
        .chartXScale(domain: 0...29)
        .modifier(AxisLabels(shown: axisLabels, x: context.text("Minutes"), y: "°C"))
        .accessibilityIdentifier(context.id("selection"))
    }

    private static let layerTimes: [LayerTime] = (1...200).map { layer in
        let part = layer <= 30 ? "Base" : layer <= 170 ? "Walls" : "Top"
        let base = layer <= 30 ? 48.0 : layer <= 170 ? 22.0 : 31.0
        let wobble = sin(Double(layer) * 0.37) * 4 + cos(Double(layer) * 1.3) * 2.5
        return LayerTime(layer: layer, seconds: base + wobble, part: part)
    }

    /// Separate values: one point per layer, each part with its own symbol as well as color.
    private var pointsChart: some View {
        let parts = (base: context.text("Base"), walls: context.text("Walls"), top: context.text("Top"))
        let name = { (part: String) -> String in part == "Base" ? parts.base : part == "Walls" ? parts.walls : parts.top }
        let average = Self.layerTimes.map(\.seconds).reduce(0, +) / Double(Self.layerTimes.count)
        return Chart {
            ForEach(Self.layerTimes) { layer in
                PointMark(x: .value("Layer", layer.layer), y: .value("Seconds", layer.seconds))
                    .foregroundStyle(by: .value("Part", name(layer.part)))
                    .symbol(by: .value("Part", name(layer.part)))
                    .symbolSize(18)
            }
            RuleMark(y: .value("Average", average))
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                .foregroundStyle(.secondary)
                .annotation(position: .top, alignment: .trailing) {
                    Text(context.text("Average \(Int(average)) s"))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
        }
        .chartXScale(domain: 0...200)
        .modifier(AxisLabels(shown: axisLabels, x: context.text("Layer"), y: context.text("Seconds")))
    }

    private static let byMaterial: [(material: String, grams: Int)] = [
        ("PLA", 412), ("PETG", 186), ("ASA", 92), ("PLA Silk", 61), ("TPU", 44),
    ]

    /// Parts of a whole, with the total in the hole and each part named in the legend.
    private var donutChart: some View {
        let total = Self.byMaterial.map(\.grams).reduce(0, +)
        return Chart(Self.byMaterial, id: \.material) { slice in
            SectorMark(angle: .value("Grams", slice.grams), innerRadius: .ratio(0.62), angularInset: 1.5)
                .cornerRadius(Tokens.Radius.s / 2)
                .foregroundStyle(by: .value("Material", context.text(slice.material)))
                .accessibilityLabel(Text(context.text(slice.material)))
                .accessibilityValue(Text("\(slice.grams) g"))
        }
        .chartLegend(position: .trailing, alignment: .center)
        .chartBackground { proxy in
            GeometryReader { geometry in
                if let frame = proxy.plotFrame {
                    let rect = geometry[frame]
                    VStack(spacing: 0) {
                        Text(Measurement(value: Double(total), unit: UnitMass.grams),
                             format: .measurement(width: .abbreviated, usage: .asProvided))
                            .font(.headline.monospacedDigit())
                        Text(context.text("in total"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .position(x: rect.midX, y: rect.midY)
                }
            }
        }
    }
}

extension View {
    /// A product color (rule 32) when one is given; otherwise the Gallery's theme tint stays.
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

// MARK: - Timers and dates

private struct TimersStage: View {
    let context: EntryContext
    @Environment(\.isGalleryThumbnail) private var isThumbnail
    @Environment(\.isGallerySnapshot) private var isSnapshot
    /// Fixed when the stage appears, so the times on it are stable while it's open.
    @State private var now = Date.now

    /// Cards and snapshots draw one moment instead of a clock that moves under them.
    private var still: Bool { isThumbnail || isSnapshot }
    private var started: Date { now.addingTimeInterval(-52 * 60) }
    private var ends: Date { now.addingTimeInterval(72 * 60) }
    private var finished: Date { now.addingTimeInterval(-3 * 60 * 60 - 20 * 60) }

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
            switch context.variant {
            case "relative": relative
            case "timeline": timeline
            case "dates": dates
            default: countdown
            }
        }
        .frame(maxWidth: 440, alignment: .leading)
        .padding(Tokens.Spacing.l)
        .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.l))
        .accessibilityIdentifier(context.id("times"))
    }

    private func row(_ label: String, code: String, @ViewBuilder value: () -> some View) -> some View {
        LabeledContent {
            value()
                .font(.body.monospacedDigit())
                .multilineTextAlignment(.trailing)
        } label: {
            Text(label)
            Text(verbatim: code).font(.caption.monospaced())
        }
    }

    @ViewBuilder private var countdown: some View {
        row(context.text("Time left"), code: "Text(timerInterval:countsDown:)") {
            if still { Text("1:12:00") } else { Text(timerInterval: now...ends, countsDown: true) }
        }
        row(context.text("Printing for"), code: ".timer(countingUpIn:)") {
            if still { Text("52:00") } else { Text(now, format: .timer(countingUpIn: started..<ends)) }
        }
        row(context.text("Ends"), code: "Text(_:style: .time)") {
            Text(ends, style: .time)
        }
    }

    @ViewBuilder private var relative: some View {
        row(context.text("Last print finished"), code: "Text(_:style: .relative)") {
            if still { Text(context.text("3 hr, 20 min")) } else { Text(finished, style: .relative) }
        }
        row(context.text("Started"), code: ".reference(to:)") {
            Text(started, format: .reference(to: now))
        }
        row(context.text("Since the last check"), code: "Text(_:style: .offset)") {
            if still { Text("-52 min") } else { Text(started, style: .offset) }
        }
    }

    /// A clock drawn from the schedule: the system redraws it once a second.
    @ViewBuilder private var timeline: some View {
        if still {
            clock(at: now)
        } else {
            TimelineView(.periodic(from: now, by: 1)) { timeline in
                clock(at: timeline.date)
            }
        }
        Text(context.text("TimelineView redraws on its schedule; the view never keeps its own timer."))
            .font(.footnote)
            .foregroundStyle(.secondary)
    }

    private func clock(at date: Date) -> some View {
        let elapsed = date.timeIntervalSince(started)
        let fraction = min(1, max(0, elapsed / ends.timeIntervalSince(started)))
        return HStack(spacing: Tokens.Spacing.l) {
            Gauge(value: fraction) {
                Text(context.text("Print"))
            } currentValueLabel: {
                Text(fraction, format: .percent.precision(.fractionLength(0)))
            }
            .gaugeStyle(.accessoryCircularCapacity)
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(Duration.seconds(Int(elapsed)), format: .time(pattern: .hourMinuteSecond))
                    .font(.title2.monospacedDigit())
                Text(context.text("of \(ListSamples.duration(124)) on Ender 3 Pro"))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private static let sample = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 13, hour: 14, minute: 5)) ?? .now
    private static let sampleEnd = sample.addingTimeInterval(124 * 60)

    @ViewBuilder private var dates: some View {
        row(context.text("Sliced"), code: "Text(_:style: .date)") {
            Text(Self.sample, style: .date)
        }
        row(context.text("At"), code: "Text(_:style: .time)") {
            Text(Self.sample, style: .time)
        }
        row(context.text("Printed"), code: "Text(start...end)") {
            Text(Self.sample...Self.sampleEnd)
        }
        row(context.text("Added"), code: ".dateTime.weekday().day().month()") {
            Text(Self.sample, format: .dateTime.weekday(.wide).day().month(.wide))
        }
    }
}

// MARK: - Number formats

private struct NumberFormatsStage: View {
    let context: EntryContext

    private var locale: Locale {
        switch context.choice("locale") {
        case "English (US)": Locale(identifier: "en_US")
        case "German": Locale(identifier: "de_DE")
        case "Arabic (Egypt)": Locale(identifier: "ar_EG")
        default: .autoupdatingCurrent
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                switch context.variant {
                case "length": lengths
                case "mass": weights
                case "percent": percentages
                case "duration": durations
                default: temperatures
                }
                Section {
                    LabeledContent(context.text("Region"), value: locale.identifier)
                } footer: {
                    Text(context.text("Change the region in Controls to see the same values in another locale."))
                }
            }
            .environment(\.locale, locale)
            .navigationTitle(context.text("Formats"))
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func row(_ label: String, code: String, _ value: Text) -> some View {
        LabeledContent {
            value.monospacedDigit()
        } label: {
            Text(label)
            Text(verbatim: code).font(.caption.monospaced())
        }
    }

    private static let nozzle = Measurement(value: 215, unit: UnitTemperature.celsius)
    private static let bed = Measurement(value: 60, unit: UnitTemperature.celsius)

    @ViewBuilder private var temperatures: some View {
        Section {
            row(context.text("Nozzle"), code: ".abbreviated, .asProvided",
                Text(Self.nozzle, format: .measurement(width: .abbreviated, usage: .asProvided)))
            row(context.text("Nozzle"), code: ".narrow, .asProvided",
                Text(Self.nozzle, format: .measurement(width: .narrow, usage: .asProvided)))
            row(context.text("Nozzle"), code: ".wide, .asProvided",
                Text(Self.nozzle, format: .measurement(width: .wide, usage: .asProvided)))
            row(context.text("Bed"), code: ".abbreviated, .weather",
                Text(Self.bed, format: .measurement(width: .abbreviated, usage: .weather)))
        } header: {
            Text(context.text("Temperatures"))
        } footer: {
            Text(context.text("As provided keeps °C, as slicers do. Weather converts to the region's own unit."))
        }
    }

    @ViewBuilder private var lengths: some View {
        Section {
            row(context.text("Nozzle"), code: ".asProvided, 1 decimal",
                Text(Measurement(value: 0.4, unit: UnitLength.millimeters),
                     format: .measurement(width: .abbreviated, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(1)))))
            row(context.text("Layer height"), code: ".asProvided, 2 decimals",
                Text(Measurement(value: 0.2, unit: UnitLength.millimeters),
                     format: .measurement(width: .abbreviated, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(2)))))
            row(context.text("Filament diameter"), code: ".asProvided",
                Text(Measurement(value: 1.75, unit: UnitLength.millimeters), format: .measurement(width: .abbreviated, usage: .asProvided)))
            row(context.text("Filament used"), code: ".wide, .asProvided",
                Text(Measurement(value: 4.62, unit: UnitLength.meters), format: .measurement(width: .wide, usage: .asProvided)))
            row(context.text("Model height"), code: ".general",
                Text(Measurement(value: 48, unit: UnitLength.millimeters), format: .measurement(width: .abbreviated, usage: .general)))
        } header: {
            Text(context.text("Lengths"))
        }
    }

    @ViewBuilder private var weights: some View {
        Section {
            row(context.text("Benchy"), code: ".asProvided",
                Text(Measurement(value: 14, unit: UnitMass.grams), format: .measurement(width: .abbreviated, usage: .asProvided)))
            row(context.text("This month"), code: ".asProvided, grouped",
                Text(Measurement(value: 1_240, unit: UnitMass.grams), format: .measurement(width: .abbreviated, usage: .asProvided)))
            row(context.text("Spool"), code: ".wide, .asProvided",
                Text(Measurement(value: 1, unit: UnitMass.kilograms), format: .measurement(width: .wide, usage: .asProvided)))
            row(context.text("Spool"), code: ".general",
                Text(Measurement(value: 1, unit: UnitMass.kilograms), format: .measurement(width: .abbreviated, usage: .general)))
        } header: {
            Text(context.text("Weights"))
        }
    }

    @ViewBuilder private var percentages: some View {
        Section {
            row(context.text("Done"), code: ".percent", Text(0.42, format: .percent))
            row(context.text("Done"), code: ".percent, 1 decimal", Text(0.4237, format: .percent.precision(.fractionLength(1))))
            row(context.text("Infill"), code: ".percent", Text(0.15, format: .percent))
            row(context.text("Fan"), code: ".percent", Text(1, format: .percent))
            row(context.text("Flow"), code: ".percent, sign", Text(0.04, format: .percent.sign(strategy: .always())))
        } header: {
            Text(context.text("Percentages"))
        }
    }

    @ViewBuilder private var durations: some View {
        Section {
            row(context.text("Print time"), code: ".units([.hours, .minutes])",
                Text(Duration.seconds(4_320), format: .units(allowed: [.hours, .minutes], width: .abbreviated)))
            row(context.text("Print time"), code: ".units(width: .narrow)",
                Text(Duration.seconds(4_320), format: .units(allowed: [.hours, .minutes], width: .narrow)))
            row(context.text("Print time"), code: ".time(pattern: .hourMinuteSecond)",
                Text(Duration.seconds(4_320), format: .time(pattern: .hourMinuteSecond)))
            row(context.text("Layer"), code: ".units(width: .wide)",
                Text(Duration.seconds(270), format: .units(allowed: [.minutes, .seconds], width: .wide)))
            row(context.text("Long print"), code: ".units(maximumUnitCount: 2)",
                Text(Duration.seconds(2 * 86_400 + 5 * 3_600 + 12 * 60),
                     format: .units(allowed: [.days, .hours, .minutes], width: .abbreviated, maximumUnitCount: 2)))
        } header: {
            Text(context.text("Durations"))
        }
    }
}
