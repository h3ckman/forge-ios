// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// The native entries in this group: iOS's own controls, as Apple ships them (`docs/gallery.md`).
/// Widgets, the Live Activity and the Control Center control are drawn here as plain views with
/// the sample print; the real ones are WidgetKit and ActivityKit in the app's widget extension.
enum GlanceEntries {
    static let all: [GalleryEntry] = [liveActivity, widgets, controlCenter]

    static let liveActivity = GalleryEntry(
        id: "native.live-activity", name: "Live Activity",
        summary: "A print followed live on the Lock Screen and in the Dynamic Island.",
        group: .glance, layer: .native,
        variants: [Variant("expanded", "Expanded"), Variant("compact", "Compact"), Variant("minimal", "Minimal"),
                   Variant("lock-screen", "Lock Screen")],
        controls: [.textLength, .choice("phase", "Print", GlanceSamplePrint.Phase.allCases.map(\.rawValue)),
                   .count("progress", "Progress %", 0...100, initial: 42)],
        rules: [6, 9, 36, 41, 42],
        builtFrom: ["ActivityConfiguration", "DynamicIsland", "DynamicIslandExpandedRegion", "ProgressView(value:)",
                    "Text(timerInterval:)", "Button(intent:)"],
        usedIn: ["Printer", "Lock Screen", "Dynamic Island"],
        whenToUse: "One print, from the moment it starts in Thingforge until it finishes or fails: percent and time left at a glance, Pause from the expanded view and the Lock Screen.",
        whenNotToUse: "Not for something without a clear end, not for tips or news, and not for the finished print itself: that's a notification, and the activity ends.",
        motion: "It grows out of the Dynamic Island when the print starts and springs open on a long press; the numbers roll as they change. With Reduce Motion it cross-fades.",
        snippet: """
        DynamicIsland {
            DynamicIslandExpandedRegion(.leading) { PrintTitle(state) }
            DynamicIslandExpandedRegion(.trailing) { TimeLeft(state) }
            DynamicIslandExpandedRegion(.bottom) { PrintProgress(state) }
        } compactLeading: {
            ProgressRing(state.progress)
        } compactTrailing: {
            Text(state.progress, format: .percent)
        } minimal: {
            ProgressRing(state.progress)
        }
        """,
        backdrop: .darkPhoto
    ) { context in
        LiveActivityStage(context: context)
    }

    static let widgets = GalleryEntry(
        id: "native.widgets", name: "Widgets",
        summary: "The printer and the current print on the Home Screen and Lock Screen.",
        group: .glance, layer: .native,
        variants: [Variant("small", "Small"), Variant("medium", "Medium"), Variant("lock-screen", "Lock Screen")],
        states: [.full, .loading, .empty, .error],
        controls: [.textLength, .choice("phase", "Print", GlanceSamplePrint.Phase.allCases.map(\.rawValue)),
                   .count("progress", "Progress %", 0...100, initial: 42)],
        rules: [3, 13, 22, 41, 42],
        builtFrom: ["StaticConfiguration", ".supportedFamilies(_:)", ".containerBackground(for: .widget)",
                    "Gauge", ".gaugeStyle(.accessoryCircularCapacity)", ".gaugeStyle(.accessoryLinearCapacity)",
                    "ProgressView(value:)", "ConcentricRectangle"],
        usedIn: ["Home Screen", "Lock Screen", "StandBy"],
        whenToUse: "What people check again and again without opening the app: the printer's state and the print's progress, the last print's result. One idea per size; the Lock Screen gets one number or one line.",
        whenNotToUse: "Not a small copy of the app, nothing to type, no ads or tips. A finished print is a notification, not a widget change alone.",
        motion: "New entries cross-fade and numbers roll; widgets never animate on their own. With Reduce Motion it's a plain fade.",
        snippet: """
        StaticConfiguration(kind: "printer", provider: PrinterProvider()) { entry in
            PrinterWidgetView(entry: entry)
                .containerBackground(.background, for: .widget)
        }
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular,
                            .accessoryRectangular, .accessoryInline])
        """,
        stage: .screen, backdrop: .photo
    ) { context in
        WidgetsStage(context: context)
    }

    static let controlCenter = GalleryEntry(
        id: "native.control-center", name: "Control Center control",
        summary: "A printer switch and a print button in Control Center.",
        group: .glance, layer: .native,
        variants: [Variant("grid", "In Control Center"), Variant("toggle", "Toggle: Printer light"),
                   Variant("button", "Button: Pause print")],
        states: [.full, .disabled],
        controls: [.textLength],
        rules: [1, 33, 41, 42, 43],
        builtFrom: ["ControlWidget", "ControlWidgetToggle", "ControlWidgetButton", "SetValueIntent", "AppIntent",
                    ".glassEffect(.regular.interactive(), in: .circle)"],
        usedIn: ["Control Center", "Lock Screen", "Action button"],
        whenToUse: "One quick action people want without opening Thingforge: switch the printer's light, pause the print. A toggle for something that's on or off, a button for an action.",
        whenNotToUse: "Anything that needs a confirmation or a choice, and anything that starts a print or moves the printer (it goes through the preflight sheet in the app).",
        motion: "The control flexes under the finger and its symbol swaps with a replace effect; the toggle fills when on. With Reduce Motion the symbol changes at once.",
        snippet: """
        ControlWidget(kind: "printer.light") {
            ControlWidgetToggle("Printer light", isOn: light.isOn, action: SetLightIntent()) { isOn in
                Label(isOn ? "On" : "Off", systemImage: isOn ? "lightbulb.fill" : "lightbulb")
            }
        }
        """,
        backdrop: .darkPhoto
    ) { context in
        ControlCenterStage(context: context)
    }
}

// MARK: - Live Activity

private struct LiveActivityStage: View {
    let context: EntryContext

    var body: some View {
        let print = GlanceSamplePrint(context: context)
        Group {
            switch context.variant {
            case "compact": IslandCompact(context: context, print: print)
            case "minimal": IslandMinimal(context: context, print: print)
            case "lock-screen": LockScreenActivity(context: context, print: print)
            default: IslandExpanded(context: context, print: print)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(context.id("activity"))
    }
}

/// The island is always dark, whatever the appearance.
private struct Island<Content: View>: View {
    var shape: AnyShape = AnyShape(.capsule)
    @ViewBuilder let content: Content

    var body: some View {
        content
            .background(.black, in: shape)
            .environment(\.colorScheme, .dark)
    }
}

private struct IslandCompact: View {
    let context: EntryContext
    let print: GlanceSamplePrint

    var body: some View {
        Island {
            HStack(spacing: 0) {
                ZStack {
                    GlanceRing(progress: print.progress, color: Color(print.phase.color), lineWidth: Tokens.Spacing.xxs + 1)
                    Image(systemName: print.phase == .printing ? "printer.fill" : print.phase.systemImage)
                        .font(.caption2)
                        .foregroundStyle(Color(print.phase.color))
                }
                .frame(width: Tokens.Spacing.xl, height: Tokens.Spacing.xl)
                // The camera's place in the island.
                Spacer(minLength: Tokens.Spacing.xxxl * 2.4)
                Text(print.phase == .printing || print.phase == .paused ? print.percentText : context.text(print.phase.rawValue))
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .contentTransition(.numericText(value: print.progress))
                    .foregroundStyle(Color(print.phase.color))
            }
            .padding(.horizontal, Tokens.Spacing.m)
            .padding(.vertical, Tokens.Spacing.s)
        }
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(context.text("\(print.job), \(print.phase.rawValue), \(print.percentText)")))
    }
}

private struct IslandMinimal: View {
    let context: EntryContext
    let print: GlanceSamplePrint

    var body: some View {
        HStack(spacing: Tokens.Spacing.s) {
            // Another app's activity holds the island; ours shows as the minimal circle beside it.
            Island {
                HStack(spacing: 0) {
                    Image(systemName: "timer")
                        .foregroundStyle(.orange)
                    Spacer(minLength: Tokens.Spacing.xxxl * 2.4)
                    Text(verbatim: "4:59")
                        .monospacedDigit()
                        .foregroundStyle(.orange)
                }
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, Tokens.Spacing.m)
                .padding(.vertical, Tokens.Spacing.s)
            }
            .accessibilityHidden(true)
            Island(shape: AnyShape(.circle)) {
                ZStack {
                    GlanceRing(progress: print.progress, color: Color(print.phase.color), lineWidth: Tokens.Spacing.xxs + 1)
                    Image(systemName: print.phase == .printing ? "printer.fill" : print.phase.systemImage)
                        .font(.caption2)
                        .foregroundStyle(Color(print.phase.color))
                }
                .frame(width: Tokens.Spacing.xl, height: Tokens.Spacing.xl)
                .padding(Tokens.Spacing.s)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(context.text("\(print.job), \(print.percentText)")))
        }
        .fixedSize()
    }
}

/// The parts the expanded island and the Lock Screen share.
private struct ActivityDetails: View {
    let context: EntryContext
    let print: GlanceSamplePrint
    @State private var paused = false

    private var phase: GlanceSamplePrint.Phase {
        if print.phase == .printing && paused { return .paused }
        if print.phase == .paused && paused { return .printing }
        return print.phase
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            HStack(alignment: .top, spacing: Tokens.Spacing.m) {
                IconTile(systemImage: print.printer.systemImage, color: print.printer.color, size: .small)
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                    Text(context.text(print.job, long: "\(print.job), 0.2 mm, PETG"))
                        .font(.headline)
                        .lineLimit(2)
                    Text(context.text(print.printer.name))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: Tokens.Spacing.s)
                VStack(alignment: .trailing, spacing: Tokens.Spacing.xxs) {
                    Label(context.text(phase.rawValue), systemImage: phase.systemImage)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color(phase.color))
                        .contentTransition(.symbolEffect(.replace))
                    Text(context.text(print.timeLeftText))
                        .font(.subheadline)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
            ProgressView(value: print.progress) {
                EmptyView()
            } currentValueLabel: {
                HStack {
                    Text(print.percentText).monospacedDigit()
                    Spacer()
                    Label(context.text(print.nozzleText), systemImage: "flame.fill").monospacedDigit()
                }
                .font(.caption)
            }
            .accessibilityLabel(Text(context.text("Progress")))
            if print.phase == .printing || print.phase == .paused {
                HStack(spacing: Tokens.Spacing.s) {
                    Button(context.text(phase == .paused ? "Resume" : "Pause"),
                           systemImage: phase == .paused ? "play.fill" : "pause.fill") {
                        paused.toggle()
                    }
                    .contentTransition(.symbolEffect(.replace))
                    .accessibilityIdentifier(context.id("pause"))
                    Button(context.text("Camera"), systemImage: "video.fill") {}
                        .accessibilityIdentifier(context.id("camera"))
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
            }
        }
        .paced(.forge(), value: paused)
    }
}

private struct IslandExpanded: View {
    let context: EntryContext
    let print: GlanceSamplePrint

    var body: some View {
        Island(shape: AnyShape(.rect(cornerRadius: Tokens.Radius.xl * 2))) {
            ActivityDetails(context: context, print: print)
                .padding(Tokens.Spacing.xl)
        }
        .frame(maxWidth: Tokens.Spacing.xxxl * 8)
    }
}

private struct LockScreenActivity: View {
    let context: EntryContext
    let print: GlanceSamplePrint

    var body: some View {
        ActivityDetails(context: context, print: print)
            .padding(Tokens.Spacing.l)
            .background(.regularMaterial, in: .rect(cornerRadius: Tokens.Radius.xl))
            .frame(maxWidth: Tokens.Spacing.xxxl * 8)
    }
}

// MARK: - Widgets

/// What a widget shows for the entry's state: the print, a placeholder, no printer, or offline.
private struct WidgetModel {
    let state: EntryState
    let print: GlanceSamplePrint

    var printers: [Samples.Printer] { Array(Samples.printers.prefix(3)) }
    var lastPrint: Samples.Print { Samples.prints[0] }
    var offline: Samples.Printer { Samples.printers.first { $0.state == .offline } ?? Samples.printers[0] }
}

private struct WidgetsStage: View {
    let context: EntryContext

    var body: some View {
        let model = WidgetModel(state: context.state, print: GlanceSamplePrint(context: context))
        if context.variant == "lock-screen" {
            LockScreenWidgets(context: context, model: model)
        } else {
            HomeScreenWidgets(context: context, model: model)
        }
    }
}

/// Home Screen widgets at their families' proportions: a small is square, a medium is two smalls
/// and the gap between them, on a grid sized from the window.
private struct HomeScreenWidgets: View {
    let context: EntryContext
    let model: WidgetModel

    var body: some View {
        GeometryReader { geometry in
            let gap = Tokens.Spacing.xl
            let column = min((geometry.size.width - gap * 3) / 2, Tokens.Spacing.xxxl * 3.6)
            VStack(spacing: gap) {
                if context.variant == "medium" {
                    WidgetSurface { PrintersMedium(context: context, model: model) }
                        .frame(width: column * 2 + gap, height: column)
                        .accessibilityIdentifier(context.id("medium"))
                    WidgetSurface { PrintersMedium(context: context, model: model, listOnly: true) }
                        .frame(width: column * 2 + gap, height: column)
                } else {
                    HStack(spacing: gap) {
                        WidgetSurface { PrintSmall(context: context, model: model) }
                            .frame(width: column, height: column)
                            .accessibilityIdentifier(context.id("small"))
                        WidgetSurface { LastPrintSmall(context: context, model: model) }
                            .frame(width: column, height: column)
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.top, Tokens.Spacing.xxxl * 1.5)
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}

/// A widget's container: the system background, our corner radius, and the container shape that
/// concentric pieces inside take their corners from.
private struct WidgetSurface<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(Tokens.Spacing.l)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(.background, in: .rect(cornerRadius: Tokens.Radius.xl))
            .containerShape(.rect(cornerRadius: Tokens.Radius.xl))
            .accessibilityElement(children: .combine)
    }
}

private struct PrintSmall: View {
    let context: EntryContext
    let model: WidgetModel

    var body: some View {
        switch model.state {
        case .empty:
            WidgetMessage(context: context, systemImage: "printer", title: "No printer",
                          detail: "Open Thingforge to add one.")
        case .error:
            WidgetMessage(context: context, systemImage: "wifi.slash", title: model.print.printer.name,
                          detail: "Offline · seen 12 min ago")
        default:
            let print = model.print
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                HStack {
                    Image(systemName: print.phase.systemImage)
                        .foregroundStyle(Color(print.phase.color))
                    Text(context.text(print.phase.rawValue))
                        .foregroundStyle(Color(print.phase.color))
                    Spacer(minLength: 0)
                }
                .font(.caption.weight(.semibold))
                Spacer(minLength: 0)
                Text(print.percentText)
                    .font(.title.bold())
                    .monospacedDigit()
                    .contentTransition(.numericText(value: print.progress))
                Text(context.text(print.job))
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                ProgressView(value: print.progress)
                    .padding(.vertical, Tokens.Spacing.xxs)
                Text(context.text(print.timeLeftText))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .redacted(reason: model.state == .loading ? .placeholder : [])
        }
    }
}

private struct LastPrintSmall: View {
    let context: EntryContext
    let model: WidgetModel

    var body: some View {
        let last = model.lastPrint
        let symbol = Samples.models.first { $0.name == last.model }
        VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
            IconTile(systemImage: symbol?.systemImage ?? "cube.fill", color: symbol?.color ?? .orange, size: .small)
            Spacer(minLength: 0)
            Label(context.text("Done"), systemImage: "checkmark.circle.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color(Tokens.Color.Printer.done))
            Text(context.text(last.model))
                .font(.headline)
                .lineLimit(1)
            Text(context.text("\(last.minutes) min · \(last.printer)"))
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .redacted(reason: model.state == .loading ? .placeholder : [])
    }
}

private struct PrintersMedium: View {
    let context: EntryContext
    let model: WidgetModel
    var listOnly = false

    var body: some View {
        switch model.state {
        case .empty:
            WidgetMessage(context: context, systemImage: "printer", title: "No printers yet",
                          detail: "Open Thingforge to add a printer: Moonraker, OctoPrint, or export only.")
        default:
            HStack(alignment: .top, spacing: Tokens.Spacing.l) {
                if !listOnly {
                    PrintSmall(context: context, model: model)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Divider()
                }
                VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                    ForEach(listOnly ? Array(Samples.printers.prefix(4)) : model.printers) { printer in
                        PrinterLine(context: context, printer: printer,
                                    offline: model.state == .error && printer.id == model.print.printer.id)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .redacted(reason: model.state == .loading ? .placeholder : [])
        }
    }
}

private struct PrinterLine: View {
    let context: EntryContext
    let printer: Samples.Printer
    let offline: Bool

    private var state: Samples.Printer.State { offline ? .offline : printer.state }

    var body: some View {
        HStack(spacing: Tokens.Spacing.s) {
            Image(systemName: GlanceStatus.symbol(state))
                .foregroundStyle(GlanceStatus.color(state))
                .frame(width: Tokens.Spacing.l)
            VStack(alignment: .leading, spacing: 0) {
                Text(context.text(printer.name))
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                Text(context.text(GlanceStatus.word(state, printer: printer)))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }
}

private enum GlanceStatus {
    static func symbol(_ state: Samples.Printer.State) -> String {
        switch state {
        case .idle: "moon.zzz.fill"
        case .heating: "flame.fill"
        case .printing: "printer.fill"
        case .paused: "pause.circle.fill"
        case .done: "checkmark.circle.fill"
        case .error: "exclamationmark.triangle.fill"
        case .offline: "wifi.slash"
        }
    }

    static func color(_ state: Samples.Printer.State) -> AdaptiveColor {
        switch state {
        case .idle: Tokens.Color.Printer.idle
        case .heating: Tokens.Color.Printer.heating
        case .printing: Tokens.Color.Printer.printing
        case .paused: Tokens.Color.Printer.paused
        case .done: Tokens.Color.Printer.done
        case .error: Tokens.Color.Printer.error
        case .offline: Tokens.Color.Printer.offline
        }
    }

    static func word(_ state: Samples.Printer.State, printer: Samples.Printer) -> String {
        switch state {
        case .idle: "Idle"
        case .heating: "Heating · \(printer.nozzle) °C"
        case .printing: "Printing · \(Int(printer.progress * 100)) %"
        case .paused: "Paused · \(Int(printer.progress * 100)) %"
        case .done: "Done"
        case .error: "Error"
        case .offline: "Offline"
        }
    }
}

/// An empty or offline widget: what's missing, and what to do (rule 22).
private struct WidgetMessage: View {
    let context: EntryContext
    let systemImage: String
    let title: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
            Image(systemName: systemImage)
                .font(.title2)
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
            Text(context.text(title))
                .font(.headline)
                .lineLimit(2)
            Text(context.text(detail))
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(3)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The Lock Screen: the inline accessory beside the date, the clock, and circular and
/// rectangular accessories under it, all in the Lock Screen's single vibrant colour.
private struct LockScreenWidgets: View {
    let context: EntryContext
    let model: WidgetModel

    private var sampleDate: Date {
        DateComponents(calendar: .current, year: 2026, month: 12, day: 14, hour: 10, minute: 24).date ?? .now
    }

    private var print: GlanceSamplePrint { model.print }

    var body: some View {
        ZStack(alignment: .top) {
            Backdrop(.darkPhoto)
                .ignoresSafeArea()
            VStack(spacing: Tokens.Spacing.xs) {
                HStack(spacing: Tokens.Spacing.s) {
                    Text(sampleDate, format: .dateTime.weekday(.abbreviated).day().month(.abbreviated))
                    inline
                        .accessibilityIdentifier(context.id("inline"))
                }
                .font(.headline)
                Text(sampleDate, format: .dateTime.hour(.defaultDigits(amPM: .omitted)).minute())
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .scaleEffect(2.2)
                    .padding(.vertical, Tokens.Spacing.xl)
                HStack(spacing: Tokens.Spacing.m) {
                    circularProgress
                        .accessibilityIdentifier(context.id("circular"))
                    circularNozzle
                    rectangular
                        .accessibilityIdentifier(context.id("rectangular"))
                }
                .padding(.top, Tokens.Spacing.s)
            }
            .foregroundStyle(.white)
            .padding(.top, Tokens.Spacing.xxxl)
            .padding(.horizontal, Tokens.Spacing.l)
            .redacted(reason: model.state == .loading ? .placeholder : [])
        }
        .environment(\.colorScheme, .dark)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    @ViewBuilder private var inline: some View {
        switch model.state {
        case .empty: Label(context.text("No printer"), systemImage: "printer")
        case .error: Label(context.text("\(print.printer.name) offline"), systemImage: "wifi.slash")
        default: Label(context.text("\(print.printer.name) \(print.percentText)"), systemImage: print.phase.systemImage)
        }
    }

    private var circularProgress: some View {
        Gauge(value: model.state == .full || model.state == .loading ? print.progress : 0) {
            Image(systemName: "printer.fill")
        } currentValueLabel: {
            switch model.state {
            case .empty: Image(systemName: "plus")
            case .error: Image(systemName: "wifi.slash")
            default: Text(Int(print.progress * 100), format: .number).monospacedDigit()
            }
        }
        .gaugeStyle(.accessoryCircularCapacity)
        .padding(Tokens.Spacing.xxs)
        .background(.white.opacity(0.16), in: .circle)
        .accessibilityLabel(Text(context.text("Print progress")))
    }

    private var circularNozzle: some View {
        Gauge(value: Double(model.state == .full || model.state == .loading ? print.printer.nozzle : 0), in: 0...300) {
            Image(systemName: "flame.fill")
        } currentValueLabel: {
            Text(model.state == .full || model.state == .loading ? "\(print.printer.nozzle)" : "–").monospacedDigit()
        } minimumValueLabel: {
            Text(verbatim: "0")
        } maximumValueLabel: {
            Text(verbatim: "300")
        }
        .gaugeStyle(.accessoryCircular)
        .padding(Tokens.Spacing.xxs)
        .background(.white.opacity(0.16), in: .circle)
        .accessibilityLabel(Text(context.text("Nozzle temperature")))
    }

    private var rectangular: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
            switch model.state {
            case .empty:
                Label(context.text("No printer"), systemImage: "printer").font(.headline)
                Text(context.text("Add one in Thingforge")).font(.caption)
            case .error:
                Label(context.text(print.printer.name), systemImage: "wifi.slash").font(.headline)
                Text(context.text("Offline · seen 12 min ago")).font(.caption)
            default:
                Label(context.text(print.job), systemImage: print.phase.systemImage)
                    .font(.headline)
                    .lineLimit(1)
                Text(context.text("\(print.percentText) · \(print.timeLeftText)"))
                    .font(.caption)
                    .lineLimit(1)
                Gauge(value: print.progress) { EmptyView() }
                    .gaugeStyle(.accessoryLinearCapacity)
            }
        }
        .padding(Tokens.Spacing.s)
        .frame(maxWidth: Tokens.Spacing.xxxl * 4, alignment: .leading)
        .background(.white.opacity(0.16), in: .rect(cornerRadius: Tokens.Radius.l))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Control Center

private struct ControlCenterStage: View {
    let context: EntryContext
    @State private var lightOn = true
    @State private var paused = false

    private var disabled: Bool { context.state == .disabled }
    private var diameter: CGFloat { Tokens.Size.hitTarget * 1.6 }

    var body: some View {
        Group {
            switch context.variant {
            case "toggle":
                HStack(spacing: Tokens.Spacing.l) {
                    lightSmall
                    lightWide
                }
            case "button":
                HStack(spacing: Tokens.Spacing.l) {
                    pauseSmall
                    pauseWide
                }
            default:
                VStack(spacing: Tokens.Spacing.l) {
                    HStack(spacing: Tokens.Spacing.l) {
                        lightSmall
                        pauseSmall
                    }
                    pauseWide
                    lightWide
                }
            }
        }
        .disabled(disabled)
        .opacity(disabled ? 0.6 : 1)
        .environment(\.colorScheme, .dark)
        .paced(.forge(), value: lightOn)
        .paced(.forge(), value: paused)
        .sensoryFeedback(.selection, trigger: lightOn)
        .sensoryFeedback(.impact(weight: .medium), trigger: paused)
    }

    private var lightGlass: Glass {
        lightOn && !disabled ? .regular.tint(Color(Tokens.Brand.emberGlow)).interactive() : .regular.interactive()
    }

    private var lightSymbol: some View {
        Image(systemName: lightOn ? "lightbulb.fill" : "lightbulb")
            .font(.title2)
            .foregroundStyle(lightOn && !disabled ? AnyShapeStyle(.black) : AnyShapeStyle(.white))
            .contentTransition(.symbolEffect(.replace))
    }

    private var lightSmall: some View {
        Button { lightOn.toggle() } label: {
            lightSymbol
                .frame(width: diameter, height: diameter)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .glassEffect(lightGlass, in: .circle)
        .accessibilityLabel(Text(context.text("Printer light")))
        .accessibilityValue(Text(context.text(lightOn ? "On" : "Off")))
        .accessibilityAddTraits(.isToggle)
        .accessibilityIdentifier(context.id("light"))
    }

    private var lightWide: some View {
        Button { lightOn.toggle() } label: {
            HStack(spacing: Tokens.Spacing.m) {
                lightSymbol
                VStack(alignment: .leading, spacing: 0) {
                    Text(context.text("Printer light", long: "Ender 3 Pro light"))
                        .font(.subheadline.weight(.semibold))
                    Text(context.text(disabled ? "Not connected" : lightOn ? "On" : "Off"))
                        .font(.caption)
                        .opacity(0.8)
                }
                .foregroundStyle(lightOn && !disabled ? AnyShapeStyle(.black) : AnyShapeStyle(.white))
                .lineLimit(2)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, Tokens.Spacing.l)
            .frame(width: diameter * 2 + Tokens.Spacing.l)
            .frame(minHeight: diameter)
            .contentShape(.rect(cornerRadius: Tokens.Radius.xl))
        }
        .buttonStyle(.plain)
        .glassEffect(lightGlass, in: .rect(cornerRadius: Tokens.Radius.xl))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(context.text("Printer light")))
        .accessibilityValue(Text(context.text(lightOn ? "On" : "Off")))
        .accessibilityAddTraits([.isToggle, .isButton])
        .accessibilityIdentifier(context.id("light-wide"))
    }

    private var pauseSymbol: some View {
        Image(systemName: paused ? "play.fill" : "pause.fill")
            .font(.title2)
            .foregroundStyle(.white)
            .contentTransition(.symbolEffect(.replace))
    }

    private var pauseSmall: some View {
        Button { paused.toggle() } label: {
            pauseSymbol
                .frame(width: diameter, height: diameter)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .circle)
        .accessibilityLabel(Text(context.text(paused ? "Resume print" : "Pause print")))
        .accessibilityIdentifier(context.id("pause"))
    }

    private var pauseWide: some View {
        Button { paused.toggle() } label: {
            HStack(spacing: Tokens.Spacing.m) {
                pauseSymbol
                VStack(alignment: .leading, spacing: 0) {
                    Text(context.text(paused ? "Resume print" : "Pause print"))
                        .font(.subheadline.weight(.semibold))
                    Text(context.text(disabled ? "Not connected" : paused ? "Paused at 42 %" : "tower.3mf · 42 %"))
                        .font(.caption)
                        .opacity(0.8)
                        .monospacedDigit()
                }
                .foregroundStyle(.white)
                .lineLimit(2)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, Tokens.Spacing.l)
            .frame(width: diameter * 2 + Tokens.Spacing.l)
            .frame(minHeight: diameter)
            .contentShape(.rect(cornerRadius: Tokens.Radius.xl))
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: Tokens.Radius.xl))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(context.text(paused ? "Resume print" : "Pause print")))
        .accessibilityValue(Text(context.text(paused ? "Paused at 42 %" : "tower.3mf, 42 %")))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier(context.id("pause-wide"))
    }
}
