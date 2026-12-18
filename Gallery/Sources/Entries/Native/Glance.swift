// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// The native entries in this group: iOS's own controls, as Apple ships them (`docs/ui/gallery.md`).
/// Widgets, the Live Activity, notifications and the other system surfaces are drawn here and in
/// `Glance/` as plain views with the sample print; the real ones are WidgetKit, ActivityKit,
/// UserNotifications and UIKit's shortcut items in the app and its widget extension.
enum GlanceEntries {
    static let all: [GalleryEntry] = [liveActivity, widgets, standBy, controlCenter, notifications, quickActions,
                                      spotlight]

    static let liveActivity = GalleryEntry(
        id: "native.live-activity", name: "Live Activity",
        summary: "A print followed live on the Lock Screen and in the Dynamic Island.",
        group: .glance, layer: .native,
        variants: [Variant("expanded", "Expanded"), Variant("compact", "Compact"), Variant("minimal", "Minimal"),
                   Variant("lock-screen", "Lock Screen"), Variant("alert", "Alert: first layer done"),
                   Variant("stale", "Out of date")],
        states: [.full, .loading, .error],
        controls: [.textLength, .choice("phase", "Print", GlanceSamplePrint.Phase.allCases.map(\.rawValue)),
                   .count("progress", "Progress %", 0...100, initial: 42)],
        rules: [6, 9, 22, 36, 41, 42],
        builtFrom: ["ActivityConfiguration", "DynamicIsland", "DynamicIslandExpandedRegion", "ProgressView(value:)",
                    "Text(timerInterval:)", "Button(intent:)",
                    "AlertConfiguration", "ActivityContent(state:staleDate:)"],
        usedIn: ["Printer", "Lock Screen", "Dynamic Island"],
        whenToUse: "One print, from the moment it starts in Thingforge until it finishes or fails: percent and time left at a glance, Pause from the expanded view and the Lock Screen. While the printer heats there's no time left yet, so it says so. An alert lights the screen only for moments worth a look (first layer done, print failed); past its stale date it says how old the numbers are.",
        whenNotToUse: "Not for something without a clear end, not for tips or news, and not for the finished print itself: that's a notification, and the activity ends.",
        motion: "It grows out of the Dynamic Island when the print starts and springs open on a long press; the numbers roll as they change. With Reduce Motion it cross-fades.",
        snippet: """
        DynamicIsland {
            DynamicIslandExpandedRegion(.leading) { PrintTitle(state) }
            DynamicIslandExpandedRegion(.trailing) { TimeLeft(state) }
            DynamicIslandExpandedRegion(.bottom) { PrintProgress(state) }
        } compactLeading: {
            ProgressView(value: state.progress)
                .progressViewStyle(.circular)
        } compactTrailing: {
            Text(state.progress, format: .percent)
        } minimal: {
            ProgressView(value: state.progress)
                .progressViewStyle(.circular)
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
        variants: [Variant("small", "Small"), Variant("medium", "Medium"), Variant("large", "Large"),
                   Variant("lock-screen", "Lock Screen")],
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
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryCircular,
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
                   Variant("button", "Button: Pause print"), Variant("lock-screen", "On the Lock Screen")],
        states: [.full, .disabled],
        controls: [.textLength],
        rules: [1, 33, 41, 42, 43],
        builtFrom: ["ControlWidget", "ControlWidgetToggle", "ControlWidgetButton", "SetValueIntent", "AppIntent",
                    ".glassEffect(.regular.interactive(), in: .circle)"],
        usedIn: ["Control Center", "Lock Screen", "Action button"],
        whenToUse: "One quick action people want without opening Thingforge: switch the printer's light, pause the print. A toggle for something that's on or off, a button for an action. The same control can take a Lock Screen corner in place of the torch or the camera.",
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

extension GlanceSamplePrint {
    init(printer: Samples.Printer, phase: Phase, progress: Double) {
        self.printer = printer
        self.phase = phase
        self.progress = progress
    }

    /// The print for an entry's state: Error is a failed print, Loading a printer still heating,
    /// whatever the Print control says.
    init(glance context: EntryContext) {
        let base = GlanceSamplePrint(context: context)
        switch context.state {
        case .error: self.init(printer: base.printer, phase: .failed, progress: base.progress >= 1 ? 0.42 : base.progress)
        case .loading: self.init(printer: base.printer, phase: .printing, progress: 0)
        default: self = base
        }
    }
}

/// The app's tile where the system shows an app's icon: notifications, quick actions, Spotlight.
struct GlanceAppTile: View {
    var size: IconTile.Size = .regular

    var body: some View {
        IconTile(systemImage: "flame.fill", color: .orange, size: size)
    }
}

/// What the activity is showing beyond the print itself.
private struct ActivityLook {
    /// Started, still heating: no progress or time left yet.
    var heating = false
    /// An update with an alert: first layer done.
    var alert = false
    /// Past its stale date: the last numbers, and how old they are.
    var stale = false
}

private struct LiveActivityStage: View {
    let context: EntryContext

    var body: some View {
        let print = GlanceSamplePrint(glance: context)
        let look = ActivityLook(heating: context.state == .loading, alert: context.variant == "alert",
                                stale: context.variant == "stale")
        Group {
            switch context.variant {
            case "compact": IslandCompact(context: context, print: print, look: look)
            case "minimal": IslandMinimal(context: context, print: print, look: look)
            case "lock-screen", "stale": LockScreenActivity(context: context, print: print, look: look)
            default: IslandExpanded(context: context, print: print, look: look)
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

/// The ring, or the flame while the printer heats, that leads the compact and minimal island.
private struct ActivityMark: View {
    let print: GlanceSamplePrint
    let look: ActivityLook

    private var color: Color { look.heating ? Color(Tokens.Color.Printer.heating) : Color(print.phase.color) }

    var body: some View {
        ZStack {
            ProgressView(value: look.heating ? 0 : print.progress)
                .progressViewStyle(.glanceRing(lineWidth: Tokens.Spacing.xxs + 1))
                .tint(color)
            Image(systemName: look.heating ? "flame.fill" : print.phase == .printing ? "printer.fill" : print.phase.systemImage)
                .font(.caption2)
                .foregroundStyle(color)
        }
        .frame(width: Tokens.Spacing.xl, height: Tokens.Spacing.xl)
    }
}

private struct IslandCompact: View {
    let context: EntryContext
    let print: GlanceSamplePrint
    let look: ActivityLook

    private var trailing: String {
        if look.heating { return "\(print.printer.nozzle)°" }
        return print.phase == .printing || print.phase == .paused ? print.percentText : context.text(print.phase.rawValue)
    }

    var body: some View {
        Island {
            HStack(spacing: 0) {
                ActivityMark(print: print, look: look)
                // The camera's place in the island.
                Spacer(minLength: Tokens.Spacing.xxxl * 2.4)
                Text(trailing)
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .contentTransition(.numericText(value: print.progress))
                    .foregroundStyle(look.heating ? Color(Tokens.Color.Printer.heating) : Color(print.phase.color))
            }
            .padding(.horizontal, Tokens.Spacing.m)
            .padding(.vertical, Tokens.Spacing.s)
        }
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(look.heating ? context.text("\(print.job), heating to \(print.nozzleText)")
                                 : context.text("\(print.job), \(print.phase.rawValue), \(print.percentText)")))
    }
}

private struct IslandMinimal: View {
    let context: EntryContext
    let print: GlanceSamplePrint
    let look: ActivityLook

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
                ActivityMark(print: print, look: look)
                    .padding(Tokens.Spacing.s)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(context.text("\(print.job), \(look.heating ? "heating" : print.percentText)")))
        }
        .fixedSize()
    }
}

/// The parts the expanded island and the Lock Screen share.
private struct ActivityDetails: View {
    let context: EntryContext
    let print: GlanceSamplePrint
    let look: ActivityLook
    @State private var paused = false

    private var phase: GlanceSamplePrint.Phase {
        if print.phase == .printing && paused { return .paused }
        if print.phase == .paused && paused { return .printing }
        return print.phase
    }

    private var statusColor: Color { look.heating ? Color(Tokens.Color.Printer.heating) : Color(phase.color) }

    /// The nozzle on its way up, for the heating state.
    private var heat: (now: Int, target: Int) { (Int(Double(print.printer.nozzle) * 0.84), print.printer.nozzle) }

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            if look.alert && print.phase != .failed { alertBanner }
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
                    Label(context.text(look.heating ? "Heating" : phase.rawValue),
                          systemImage: look.heating ? "flame.fill" : phase.systemImage)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(statusColor)
                        .contentTransition(.symbolEffect(.replace))
                    Text(context.text(look.heating ? "Starts when hot" : print.timeLeftText))
                        .font(.subheadline)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
            if look.heating {
                ProgressView(value: Double(heat.now), total: Double(heat.target)) {
                    EmptyView()
                } currentValueLabel: {
                    Label(context.text("Nozzle \(heat.now) of \(heat.target) °C"), systemImage: "flame.fill")
                        .monospacedDigit()
                        .font(.caption)
                }
                .accessibilityLabel(Text(context.text("Heating")))
            } else {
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
                .opacity(look.stale ? 0.6 : 1)
                .accessibilityLabel(Text(context.text("Progress")))
            }
            if print.phase == .failed {
                Label(context.text("Stopped: the filament ran out at layer 112."), systemImage: "exclamationmark.triangle.fill")
                    .font(.subheadline)
                    .foregroundStyle(Color(Tokens.Color.Printer.error))
            }
            if look.stale {
                Label(context.text("Updated 14 min ago · can't reach \(print.printer.name)"), systemImage: "clock.badge.exclamationmark")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            buttons
        }
        .paced(.forge(), value: paused)
    }

    private var alertBanner: some View {
        HStack(spacing: Tokens.Spacing.s) {
            Image(systemName: "checkmark.seal.fill")
                .font(.title3)
                .foregroundStyle(Color(Tokens.Color.Printer.done))
            VStack(alignment: .leading, spacing: 0) {
                Text(context.text("First layer done"))
                    .font(.headline)
                Text(context.text("Take a look before you walk away."))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var buttons: some View {
        if print.phase == .failed {
            Button(context.text("View Camera"), systemImage: "video.fill") {}
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
                .accessibilityIdentifier(context.id("camera"))
        } else if !look.stale && (print.phase == .printing || print.phase == .paused) {
            HStack(spacing: Tokens.Spacing.s) {
                if !look.heating {
                    Button(context.text(phase == .paused ? "Resume" : "Pause"),
                           systemImage: phase == .paused ? "play.fill" : "pause.fill") {
                        paused.toggle()
                    }
                    .contentTransition(.symbolEffect(.replace))
                    .accessibilityIdentifier(context.id("pause"))
                }
                if look.alert {
                    Button(context.text("Camera"), systemImage: "video.fill") {}
                        .buttonStyle(.borderedProminent).tint(.accentFill)
                        .accessibilityIdentifier(context.id("camera"))
                } else {
                    Button(context.text("Camera"), systemImage: "video.fill") {}
                        .accessibilityIdentifier(context.id("camera"))
                }
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
        }
    }
}

private struct IslandExpanded: View {
    let context: EntryContext
    let print: GlanceSamplePrint
    let look: ActivityLook

    var body: some View {
        Island(shape: AnyShape(.rect(cornerRadius: Tokens.Radius.xl * 2))) {
            ActivityDetails(context: context, print: print, look: look)
                .padding(Tokens.Spacing.xl)
        }
        .frame(maxWidth: Tokens.Spacing.xxxl * 8)
    }
}

private struct LockScreenActivity: View {
    let context: EntryContext
    let print: GlanceSamplePrint
    let look: ActivityLook

    var body: some View {
        ActivityDetails(context: context, print: print, look: look)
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
                if context.variant == "large" {
                    WidgetSurface { PrinterLarge(context: context, model: model) }
                        .frame(width: column * 2 + gap, height: column * 2 + gap)
                        .accessibilityIdentifier(context.id("large"))
                } else if context.variant == "medium" {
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

/// The large widget: the print, both temperatures, and the last prints, which stay readable from
/// the cache when the printer is offline.
private struct PrinterLarge: View {
    let context: EntryContext
    let model: WidgetModel

    private var print: GlanceSamplePrint { model.print }

    var body: some View {
        switch model.state {
        case .empty:
            WidgetMessage(context: context, systemImage: "printer", title: "No printers yet",
                          detail: "Open Thingforge to add a printer: Moonraker, OctoPrint, or export only. Recent prints show here too.")
        default:
            VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
                HStack(spacing: Tokens.Spacing.s) {
                    IconTile(systemImage: print.printer.systemImage, color: print.printer.color, size: .small)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(context.text(print.printer.name))
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                        Label(context.text(model.state == .error ? "Offline · seen 12 min ago" : print.phase.rawValue),
                              systemImage: model.state == .error ? "wifi.slash" : print.phase.systemImage)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(model.state == .error ? Color(Tokens.Color.Printer.offline) : Color(print.phase.color))
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    if model.state != .error {
                        Text(print.percentText)
                            .font(.title2.bold())
                            .monospacedDigit()
                    }
                }
                if model.state != .error {
                    VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                        Text(context.text(print.job))
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                        ProgressView(value: print.progress)
                        Text(context.text(print.timeLeftText))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    HStack(spacing: Tokens.Spacing.l) {
                        temperature("Nozzle", value: print.printer.nozzle, target: 215, systemImage: "flame.fill")
                        temperature("Bed", value: print.printer.bed, target: 60, systemImage: "square.3.layers.3d.bottom.filled")
                    }
                }
                Divider()
                Text(context.text("Recent prints"))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                ForEach(Samples.prints.prefix(model.state == .error ? 4 : 3)) { past in
                    HStack(spacing: Tokens.Spacing.s) {
                        Image(systemName: past.outcome == .done ? "checkmark.circle.fill"
                              : past.outcome == .failed ? "exclamationmark.triangle.fill" : "xmark.circle.fill")
                            .foregroundStyle(past.outcome == .done ? Color(Tokens.Color.Printer.done)
                                             : past.outcome == .failed ? Color(Tokens.Color.Printer.error) : .secondary)
                        Text(context.text(past.model))
                            .font(.caption.weight(.semibold))
                            .lineLimit(1)
                        Spacer(minLength: Tokens.Spacing.xs)
                        Text("\(past.minutes) min")
                            .font(.caption)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 0)
            }
            .redacted(reason: model.state == .loading ? .placeholder : [])
        }
    }

    private func temperature(_ name: String, value: Int, target: Int, systemImage: String) -> some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
            Label(context.text(name), systemImage: systemImage)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text("\(value) °C")
                .font(.headline)
                .monospacedDigit()
            ProgressView(value: Double(min(value, target)), total: Double(target))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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

enum GlanceStatus {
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
/// rectangular accessories under it, all in the Lock Screen's single vibrant color.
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
            case "lock-screen":
                lockScreen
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

    /// The Lock Screen's two corners, where a control can take the torch's or the camera's place.
    private var lockScreen: some View {
        VStack(spacing: Tokens.Spacing.xs) {
            Text(context.text("Monday, December 14"))
                .font(.headline)
            Text(verbatim: "10:24")
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                .scaleEffect(1.8)
                .padding(.vertical, Tokens.Spacing.l)
            Spacer(minLength: Tokens.Spacing.xxxl * 2)
            HStack {
                lightSmall
                Spacer()
                pauseSmall
            }
            .padding(.horizontal, Tokens.Spacing.l)
        }
        .foregroundStyle(.white)
        .frame(maxWidth: Tokens.Spacing.xxxl * 7)
        .padding(.vertical, Tokens.Spacing.l)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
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
