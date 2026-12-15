// SPDX-License-Identifier: AGPL-3.0-only
import Charts
import ForgeUI
import SwiftUI
import TipKit

/// The native entries in this group: iOS's own controls, as Apple ships them (`docs/gallery.md`).
enum FeedbackAndTeachingEntries {
    static let all: [GalleryEntry] = [tips, contentUnavailable, placeholders, progressFeedback, banners, sensoryFeedback]

    static let tips = GalleryEntry(
        id: "native.tips", name: "Tips",
        summary: "Teaches one control, once, where it is.",
        group: .feedbackAndTeaching, layer: .native,
        variants: [Variant("inline", "Inline"), Variant("popover", "Popover"), Variant("action", "With an action"),
                   Variant("arrow", "Inline with an arrow")],
        states: [.full],
        controls: [.textLength],
        rules: [27, 23, 39],
        builtFrom: ["TipKit", "Tip", "TipView", "TipView(_:arrowEdge:)", ".popoverTip", "Tips.Action", "tip.invalidate(reason:)",
                    "tip.resetEligibility()"],
        usedIn: ["Library (Filters)", "Printer (Pin a print)", "The plate (Measure)", "The Gallery's environment bar"],
        whenToUse: "A feature people would miss and would value, shown when it's within reach: touch and hold a model, swipe to pin a print, the plate's Measure tool.",
        whenNotToUse: "Steps needed to finish a task (put them in the page or a footer), errors, or promotions. Never more than one at a time.",
        motion: "An inline tip expands into place and pushes the content down; a popover tip grows from its control. Both collapse back when closed. With Reduce Motion they fade.",
        snippet: """
        struct PinPrintsTip: Tip {
            var title: Text { Text("Pin your favorite prints") }
            var message: Text? { Text("Swipe right on a print to keep it at the top.") }
            var image: Image? { Image(systemName: "pin") }
        }

        TipView(PinPrintsTip())
        """,
        stage: .screen, backdrop: .plain
    ) { context in
        TipsStage(context: context)
    }

    static let contentUnavailable = GalleryEntry(
        id: "native.content-unavailable", name: "Content unavailable",
        summary: "What an empty page says, and the one thing that fills it.",
        group: .feedbackAndTeaching, layer: .native,
        variants: [Variant("custom", "On a tab root"), Variant("search", "Search"), Variant("sheet", "In a sheet"),
                   Variant("offline", "Offline"), Variant("permission", "Permission denied"), Variant("error", "Error with Retry")],
        states: [.empty, .full],
        controls: [.textLength, .toggle("action", "Action", true)],
        rules: [22, 23, 26, 5],
        builtFrom: ["ContentUnavailableView", "ContentUnavailableView.search(text:)", ".overlay", ".searchable",
                    ".buttonStyle(.bordered)"],
        usedIn: ["Printer with no printers", "Library with no models", "Search with no results", "Captures"],
        whenToUse: "Any page or list with nothing to show: no printers yet, no results for a search, nothing captured. The same view says why a page can't show anything: offline, a permission that's off (with what stays on the device, rule 26), or a failure with Retry.",
        whenNotToUse: "A page that's still loading (placeholders). Never a dead end: offer the one action that helps, unless there's nothing to do.",
        motion: "Cross-fades with the content it stands in for; the list's bars and search field stay where they are. With Reduce Motion it's a plain fade.",
        snippet: """
        List(printers) { PrinterRow($0) }
            .overlay {
                if printers.isEmpty {
                    ContentUnavailableView {
                        Label("No Printers", systemImage: "printer")
                    } description: {
                        Text("Add a printer to see its status and send it prints.")
                    } actions: {
                        Button("Add Printer") { addsPrinter = true }
                            .buttonStyle(.bordered)
                    }
                }
            }
        """,
        stage: .screen, backdrop: .plain
    ) { context in
        ContentUnavailableStage(context: context)
    }

    static let placeholders = GalleryEntry(
        id: "native.placeholders", name: "Placeholders",
        summary: "Loading keeps the layout: gray shapes where the content will be.",
        group: .feedbackAndTeaching, layer: .native,
        variants: [Variant("rows", "Rows"), Variant("cards", "Cards"), Variant("known", "Keep what's known"),
                   Variant("chart", "Chart"), Variant("grid", "Picture grid")],
        states: [.loading, .full],
        controls: [.textLength, .count("rows", "Rows", 1...8, initial: 4)],
        rules: [22, 39, 44],
        builtFrom: [".redacted(reason: .placeholder)", ".unredacted()", "List", "LazyVGrid", "Chart", ".fill(.quaternary)"],
        usedIn: ["Printer while it connects", "Discover while results load", "Library on first open"],
        whenToUse: "While data you know the shape of is on its way: printer status, model cards, search results.",
        whenNotToUse: "Work that takes a while and has progress (a progress bar), or an empty result (an empty state).",
        motion: "The gray shapes cross-fade into the real content in the same place; nothing moves. With Reduce Motion it swaps at once.",
        snippet: """
        PrinterRow(printer)
            .redacted(reason: isLoading ? .placeholder : [])
        """,
        stage: .screen, backdrop: .plain
    ) { context in
        PlaceholdersStage(context: context)
    }

    static let sensoryFeedback = GalleryEntry(
        id: "native.sensory-feedback", name: "Sensory feedback",
        summary: "A haptic that confirms what just happened.",
        group: .feedbackAndTeaching, layer: .native,
        variants: [Variant("outcomes", "Outcomes"), Variant("impact", "Impact"), Variant("selection", "Selection"),
                   Variant("steps", "Increase & decrease"), Variant("level", "Level change"), Variant("alignment", "Alignment"),
                   Variant("start-stop", "Start & stop")],
        states: [.full, .disabled],
        controls: [.toggle("effects", "Symbol effects", true)],
        rules: [38, 39, 42, 43],
        builtFrom: [".sensoryFeedback(_:trigger:)", ".sensoryFeedback(trigger:_:)", ".sensoryFeedback(_:trigger:condition:)",
                    "SensoryFeedback.levelChange", "SensoryFeedback.alignment", "SensoryFeedback.start", "SensoryFeedback.stop",
                    ".symbolEffect(.bounce, value:)"],
        usedIn: ["Print finished", "Upload failed", "Temperature steppers", "Pickers", "The capture shutter"],
        whenToUse: "Confirming an outcome the person waited for (a print sent, a slice done), a change of selection, a value stepping up or down, a level passed (fan speed), something snapping into line (a model to the plate's center), or an activity starting and stopping (heating).",
        whenNotToUse: "Every tap, things the system already plays a haptic for (toggles, pickers in menus), or as the only sign that something happened.",
        motion: "Each button's symbol bounces when its haptic plays, so you can see it in the Simulator. With Reduce Motion the symbols stay still; the haptics still play.",
        snippet: """
        Button("Send", systemImage: "paperplane") { send() }
            .sensoryFeedback(.success, trigger: sentCount)
        """,
        stage: .inline(minHeight: 360), backdrop: .grouped
    ) { context in
        SensoryFeedbackStage(context: context)
    }
}

// MARK: - Tips

/// An inline tip with only its X (rule 27).
private struct PinPrintsTip: Tip {
    let titleText: String
    let messageText: String
    var id: String { "gallery.native.tips.pin" }
    var title: Text { Text(titleText) }
    var message: Text? { Text(messageText) }
    var image: Image? { Image(systemName: "pin") }
}

/// A popover tip that points at the control it teaches.
private struct MeasureTip: Tip {
    let titleText: String
    let messageText: String
    var id: String { "gallery.native.tips.measure" }
    var title: Text { Text(titleText) }
    var message: Text? { Text(messageText) }
    var image: Image? { Image(systemName: "ruler") }
}

/// An inline tip whose arrow points at the control above it.
private struct FiltersTip: Tip {
    let titleText: String
    let messageText: String
    var id: String { "gallery.native.tips.filters" }
    var title: Text { Text(titleText) }
    var message: Text? { Text(messageText) }
    var image: Image? { Image(systemName: "line.3.horizontal.decrease.circle") }
}

/// An inline tip with one link row (rule 27).
private struct SupportsTip: Tip {
    let titleText: String
    let messageText: String
    let actionTitle: String
    var id: String { "gallery.native.tips.supports" }
    var title: Text { Text(titleText) }
    var message: Text? { Text(messageText) }
    var image: Image? { Image(systemName: "square.stack.3d.up") }
    var actions: [Action] { Action(id: "learn-more", title: actionTitle) }
}

private struct TipsStage: View {
    let context: EntryContext
    /// Off on cards, so a card never opens a popover over Browse.
    @Environment(\.presentsOnAppear) private var presentsOnAppear
    @State private var status: Tips.Status = .pending
    @State private var showsHelp = false
    @State private var measured = 0

    private var pin: PinPrintsTip {
        PinPrintsTip(titleText: context.text("Pin your favorite prints"),
                     messageText: context.text("Swipe right on a print to keep it at the top.",
                                               long: "Swipe right on a print to keep it at the top of the list, above everything you print later."))
    }

    private var measure: MeasureTip {
        MeasureTip(titleText: context.text("Measure the model"),
                   messageText: context.text("Tap two points on the plate to see the distance."))
    }

    private var supports: SupportsTip {
        SupportsTip(titleText: context.text("Supports for overhangs"),
                    messageText: context.text("Turn on supports when parts of the model hang out over nothing."),
                    actionTitle: context.text("Learn More"))
    }

    private var filters: FiltersTip {
        FiltersTip(titleText: context.text("Filter by material"),
                   messageText: context.text("Show only the models you can print with the spool that's loaded."))
    }

    private var current: any Tip {
        switch context.variant {
        case "popover": measure
        case "action": supports
        case "arrow": filters
        default: pin
        }
    }

    var body: some View {
        NavigationStack {
            List {
                switch context.variant {
                case "action":
                    TipView(supports) { action in
                        if action.id == "learn-more" { showsHelp = true }
                    }
                    .accessibilityIdentifier(context.id("tip"))
                    .tipRow()
                case "popover":
                    EmptyView()
                case "arrow":
                    Section {
                        Button {
                            filters.invalidate(reason: .actionPerformed)
                        } label: {
                            Label(context.text("Filter"), systemImage: "line.3.horizontal.decrease.circle")
                        }
                        .accessibilityIdentifier(context.id("filter"))
                        TipView(filters, arrowEdge: .top)
                            .accessibilityIdentifier(context.id("tip"))
                    }
                default:
                    TipView(pin)
                        .accessibilityIdentifier(context.id("tip"))
                        .tipRow()
                }
                Section(context.text("Prints")) {
                    ForEach(Samples.prints) { print in
                        LabeledContent(context.text(print.model), value: context.text(print.printer))
                    }
                }
                Section {
                    if case .invalidated = status {
                        Button(context.text("Show the Tip Again")) {
                            Task { await reset() }
                        }
                        .accessibilityIdentifier(context.id("reset"))
                    }
                } footer: {
                    Text(note)
                }
            }
            .navigationTitle(context.text(context.variant == "popover" ? "Plate" : "Prints"))
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        measured += 1
                        measure.invalidate(reason: .actionPerformed)
                    } label: {
                        Label(context.text("Measure"), systemImage: "ruler")
                    }
                    .popoverTip(presentsOnAppear && context.variant == "popover" ? (measure as any Tip) : nil, arrowEdge: .top)
                    .accessibilityIdentifier(context.id("measure"))
                }
            }
            .sheet(isPresented: $showsHelp) {
                SupportsHelp(context: context)
            }
        }
        .task(id: context.variant) {
            for await next in current.statusUpdates { status = next }
        }
    }

    private var note: LocalizedStringKey {
        switch status {
        case .available: "A tip stays until it's read: close it, or use what it teaches."
        case .invalidated: "Closed tips stay closed. Show the tip again to see it once more."
        default: "TipKit hasn't made this tip available yet. The Gallery turns TipKit on at launch, but not under tests."
        }
    }

    private func reset() async {
        switch context.variant {
        case "popover": await measure.resetEligibility()
        case "action": await supports.resetEligibility()
        case "arrow": await filters.resetEligibility()
        default: await pin.resetEligibility()
        }
    }
}

/// A browse sheet for the tip's Learn More: large title, X trailing (rule 16).
private struct SupportsHelp: View {
    let context: EntryContext
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                Text(context.text("Supports hold up the parts of a model that hang over nothing, so they print in the air. Snap them off when the print is done."))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(Tokens.Spacing.l)
            }
            .navigationTitle(context.text("Supports"))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

// MARK: - Content unavailable

private struct ContentUnavailableStage: View {
    let context: EntryContext
    @Environment(\.presentsOnAppear) private var presentsOnAppear
    @State private var filled = false
    @State private var query = "PETG Silk"
    @State private var presented = false

    private var empty: Bool { context.state == .empty }

    var body: some View {
        switch context.variant {
        case "search": search
        case "sheet": sheetHost
        case "offline", "permission", "error": unavailable
        default: printers
        }
    }

    /// Centered on a tab root, with the one action that fills it (rule 22), tinted (rule 23).
    private var printers: some View {
        let shown = empty && !filled ? [] : Array(Samples.printers.prefix(3))
        return NavigationStack {
            List(shown) { printer in
                Label(context.text(printer.name), systemImage: printer.systemImage)
            }
            .paced(.forge(), value: filled)
            .overlay {
                if shown.isEmpty {
                    ContentUnavailableView {
                        Label(context.text("No Printers"), systemImage: "printer")
                    } description: {
                        Text(context.text("Add a printer to see its status and send it prints."))
                    } actions: {
                        if context.flag("action") {
                            Button(context.text("Add Printer")) {
                                filled = true
                            }
                            .buttonStyle(.bordered)
                            .accessibilityIdentifier(context.id("add"))
                        }
                    }
                }
            }
            .navigationTitle(context.text("Printer"))
        }
    }

    /// Why the page can't show anything, and the one thing that might fix it.
    private var unavailable: some View {
        let shown = empty && !filled ? [] : Array(Samples.printers.prefix(3))
        return NavigationStack {
            List(shown) { printer in
                Label(context.text(printer.name), systemImage: printer.systemImage)
            }
            .paced(.forge(), value: filled)
            .overlay {
                if shown.isEmpty {
                    ContentUnavailableView {
                        Label(context.text(reason.title), systemImage: reason.symbol)
                    } description: {
                        Text(context.text(reason.description))
                    } actions: {
                        if context.flag("action") {
                            Button(context.text(reason.action)) { filled = true }
                                .buttonStyle(.bordered)
                                .accessibilityIdentifier(context.id("action"))
                        }
                    }
                }
            }
            .navigationTitle(context.text(context.variant == "error" ? "Library" : "Printer"))
        }
    }

    private var reason: (title: String, symbol: String, description: String, action: String) {
        switch context.variant {
        case "offline":
            ("You're Offline", "wifi.slash",
             "Printers appear when this iPhone is back on the network they're on.", "Try Again")
        case "permission":
            ("Local Network Is Off", "lock.shield",
             "Turn on Local Network for Thingforge in Settings to find printers. It only looks on your network; nothing about it leaves this iPhone.",
             "Open Settings")
        default:
            ("Couldn't Load Printers", "exclamationmark.triangle",
             "The printer list in iCloud Drive didn't answer in time.", "Retry")
        }
    }

    private var search: some View {
        let matches = Samples.models.filter { query.isEmpty || $0.name.localizedCaseInsensitiveContains(query) }
        return NavigationStack {
            List(matches) { model in
                Label(context.text(model.name), systemImage: model.systemImage)
            }
            .overlay {
                if matches.isEmpty {
                    ContentUnavailableView.search(text: query)
                }
            }
            .searchable(text: $query, prompt: Text(context.text("Models")))
            .navigationTitle(context.text("Library"))
        }
        .onAppear { query = empty ? context.text("PETG Silk") : "" }
        .onChange(of: context.state) { query = empty ? context.text("PETG Silk") : "" }
    }

    private var sheetHost: some View {
        NavigationStack {
            List {
                PresentationsEntries.ModelRows(context: context, count: 3)
            }
            .navigationTitle(context.text("Create"))
            .stickyBar(.bottom) {
                PresentationsEntries.BottomButton(title: context.text("Captures"), systemImage: "camera.viewfinder",
                                                  id: context.id("open")) {
                    presented = true
                }
                .padding(.horizontal, Tokens.Spacing.l)
                .padding(.bottom, Tokens.Spacing.s)
            }
        }
        .sheet(isPresented: $presented) {
            CapturesSheet(context: context, empty: empty)
        }
        .onAppear { if presentsOnAppear { presented = true } }
    }
}

/// Top-aligned in a sheet (rule 22): in a scroll view it sits under the title at its own height.
private struct CapturesSheet: View {
    let context: EntryContext
    let empty: Bool
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                if empty {
                    ContentUnavailableView {
                        Label(context.text("No Captures"), systemImage: "camera.viewfinder")
                    } description: {
                        Text(context.text("Scan an object to make a model from it."))
                    } actions: {
                        if context.flag("action") {
                            Button(context.text("Scan an Object")) {}
                                .buttonStyle(.bordered)
                                .accessibilityIdentifier(context.id("scan"))
                        }
                    }
                } else {
                    LazyVStack(alignment: .leading, spacing: Tokens.Spacing.m) {
                        ForEach(Samples.models.prefix(3)) { model in
                            Label(context.text(model.name), systemImage: model.systemImage)
                        }
                    }
                    .padding(Tokens.Spacing.l)
                }
            }
            .navigationTitle(context.text("Captures"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { dismiss() }
                        .accessibilityIdentifier(context.id("close"))
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

// MARK: - Placeholders

private struct PlaceholdersStage: View {
    let context: EntryContext
    @State private var reloading = false

    private var loading: Bool { context.state == .loading || reloading }
    private var count: Int { context.count("rows") }

    var body: some View {
        NavigationStack {
            Group {
                switch context.variant {
                case "cards": cards
                case "known": known
                case "chart": chart
                case "grid": grid
                default: rows
                }
            }
            .paced(.forge(), value: loading)
            .navigationTitle(context.text(placeholderTitle))
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        Task { await reload() }
                    } label: {
                        Label(context.text("Reload"), systemImage: "arrow.clockwise")
                    }
                    .disabled(loading)
                    .accessibilityIdentifier(context.id("reload"))
                }
            }
        }
    }

    private var placeholderTitle: String {
        switch context.variant {
        case "cards": "Discover"
        case "chart": "Ender 3 Pro"
        case "grid": "Captures"
        default: "Printers"
        }
    }

    /// The chart's box, title and axes keep their place; the plot is a gray block until the
    /// readings arrive.
    private var chart: some View {
        ScrollView {
            GroupBox {
                Group {
                    if loading {
                        RoundedRectangle(cornerRadius: Tokens.Radius.m)
                            .fill(.quaternary)
                            .accessibilityLabel(Text(context.text("Loading temperatures")))
                    } else {
                        Chart(Samples.nozzleHistory, id: \.minute) { sample in
                            LineMark(x: .value("Minute", sample.minute), y: .value("Temperature", sample.celsius))
                                .interpolationMethod(.monotone)
                        }
                        .chartYScale(domain: 0...250)
                    }
                }
                .frame(height: 200)
            } label: {
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                    Text(context.text("Temperature"))
                    Text(context.text("Last 30 minutes")).font(.footnote).foregroundStyle(.secondary).fontWeight(.regular)
                }
            }
            .redacted(reason: loading ? .placeholder : [])
            .padding(Tokens.Spacing.l)
        }
        .background(Backdrop.groupedBackground)
        .accessibilityIdentifier(context.id("chart"))
    }

    /// Square pictures: gray squares until each picture arrives, in the same grid.
    private var grid: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: Tokens.Spacing.xs)], spacing: Tokens.Spacing.xs) {
                ForEach(0..<max(count * 3, 6), id: \.self) { index in
                    let model = Samples.models[index % Samples.models.count]
                    Rectangle()
                        .fill(loading ? AnyShapeStyle(.quaternary) : AnyShapeStyle(model.color.gradient))
                        .aspectRatio(1, contentMode: .fit)
                        .overlay {
                            if !loading {
                                Image(systemName: model.systemImage)
                                    .font(.title)
                                    .foregroundStyle(.white)
                            }
                        }
                        .clipShape(.rect(cornerRadius: Tokens.Radius.s))
                        .accessibilityLabel(Text(loading ? context.text("Loading") : context.text(model.name)))
                }
            }
            .padding(Tokens.Spacing.l)
        }
        .accessibilityIdentifier(context.id("grid"))
    }

    private func reload() async {
        reloading = true
        try? await Task.sleep(for: .seconds(1.5))
        reloading = false
    }

    private var printers: [Samples.Printer] {
        (0..<count).map { Samples.printers[$0 % Samples.printers.count] }
    }

    private var rows: some View {
        List(Array(printers.enumerated()), id: \.offset) { _, printer in
            PrinterLine(context: context, printer: printer, keepsName: false)
        }
        .redacted(reason: loading ? .placeholder : [])
        .accessibilityIdentifier(context.id("list"))
    }

    /// The names are known before the status arrives, so they stay (`unredacted`).
    private var known: some View {
        List(Array(printers.enumerated()), id: \.offset) { _, printer in
            PrinterLine(context: context, printer: printer, keepsName: true)
        }
        .redacted(reason: loading ? .placeholder : [])
        .accessibilityIdentifier(context.id("list"))
    }

    private var cards: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: Tokens.Spacing.m)], spacing: Tokens.Spacing.m) {
                ForEach(Array(Samples.models.prefix(max(count, 2)).enumerated()), id: \.offset) { _, model in
                    VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                        IconTile(systemImage: model.systemImage, color: model.color, size: .large)
                        Text(context.text(model.name)).font(.headline).lineLimit(2)
                        Text("\(context.text(model.author)) · \(model.license)")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(Tokens.Spacing.m)
                    .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.l))
                }
            }
            .padding(Tokens.Spacing.l)
            .redacted(reason: loading ? .placeholder : [])
        }
        .background(Backdrop.groupedBackground)
        .accessibilityIdentifier(context.id("grid"))
    }
}

private struct PrinterLine: View {
    let context: EntryContext
    let printer: Samples.Printer
    let keepsName: Bool

    var body: some View {
        HStack(spacing: Tokens.Spacing.m) {
            IconTile(systemImage: printer.systemImage, color: printer.color, size: .small)
                .modifier(Unredacted(on: keepsName))
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(context.text(printer.name))
                    .modifier(Unredacted(on: keepsName))
                Text("\(context.text(printer.state.rawValue.capitalized)) · \(printer.nozzle) °C / \(printer.bed) °C")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            if printer.state == .printing || printer.state == .paused {
                Text("\(Int(printer.progress * 100)) %").monospacedDigit().foregroundStyle(.secondary)
            }
        }
    }
}

private struct Unredacted: ViewModifier {
    let on: Bool
    func body(content: Content) -> some View {
        if on { content.unredacted() } else { content }
    }
}

// MARK: - Sensory feedback

private struct SensoryFeedbackStage: View {
    let context: EntryContext
    @State private var success = 0
    @State private var warning = 0
    @State private var error = 0
    @State private var light = 0
    @State private var medium = 0
    @State private var heavy = 0
    @State private var part = "Nozzle"
    @State private var nozzle = 215
    @State private var picks = 0
    @State private var fan = 50.0
    @State private var offset = 72.0
    @State private var heating = false

    private var effects: Bool { context.flag("effects") }

    var body: some View {
        VStack(spacing: Tokens.Spacing.l) {
            Group {
                switch context.variant {
                case "impact": impact
                case "selection": selection
                case "steps": steps
                case "level": level
                case "alignment": alignment
                case "start-stop": startStop
                default: outcomes
                }
            }
            .disabled(context.state == .disabled)
            Label("Haptics play only on a device. Each symbol bounces when its haptic plays.", systemImage: "iphone.radiowaves.left.and.right")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: Tokens.Size.inspectorWidth * 1.5)
    }

    private var outcomes: some View {
        HStack(spacing: Tokens.Spacing.m) {
            FeedbackButton(title: context.text("Sent"), systemImage: "checkmark.circle.fill",
                           color: Color(Tokens.Color.Status.success), count: $success, effects: effects, id: context.id("success"))
                .sensoryFeedback(.success, trigger: success)
            FeedbackButton(title: context.text("Low filament"), systemImage: "exclamationmark.triangle.fill",
                           color: Color(Tokens.Color.Status.warning), count: $warning, effects: effects, id: context.id("warning"))
                .sensoryFeedback(.warning, trigger: warning)
            FeedbackButton(title: context.text("Upload failed"), systemImage: "xmark.octagon.fill",
                           color: Color(Tokens.Color.Status.critical), count: $error, effects: effects, id: context.id("error"))
                .sensoryFeedback(.error, trigger: error)
        }
    }

    private var impact: some View {
        HStack(spacing: Tokens.Spacing.m) {
            FeedbackButton(title: context.text("Light"), systemImage: "circle", color: .secondary,
                           count: $light, effects: effects, id: context.id("light"))
                .sensoryFeedback(.impact(weight: .light), trigger: light)
            FeedbackButton(title: context.text("Medium"), systemImage: "circle.circle", color: .secondary,
                           count: $medium, effects: effects, id: context.id("medium"))
                .sensoryFeedback(.impact(weight: .medium), trigger: medium)
            FeedbackButton(title: context.text("Heavy"), systemImage: "circle.circle.fill", color: .secondary,
                           count: $heavy, effects: effects, id: context.id("heavy"))
                .sensoryFeedback(.impact(weight: .heavy), trigger: heavy)
        }
    }

    private var selection: some View {
        VStack(spacing: Tokens.Spacing.m) {
            Image(systemName: part == "Nozzle" ? "flame" : part == "Bed" ? "square.3.layers.3d.bottom.filled" : "fan")
                .font(.largeTitle)
                .foregroundStyle(.secondary)
                .symbolEffect(.bounce, value: effects ? picks : 0)
                .accessibilityHidden(true)
            Picker(context.text("Heater"), selection: $part) {
                ForEach(["Nozzle", "Bed", "Fan"], id: \.self) { Text(context.text($0)).tag($0) }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier(context.id("picker"))
        }
        .sensoryFeedback(.selection, trigger: part)
        .onChange(of: part) { picks += 1 }
    }

    private var steps: some View {
        HStack(spacing: Tokens.Spacing.l) {
            Button {
                nozzle -= 5
            } label: {
                Label(context.text("Cooler"), systemImage: "minus").labelStyle(.iconOnly)
                    .frame(width: Tokens.Size.hitTarget, height: Tokens.Size.hitTarget)
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.circle)
            .disabled(nozzle <= 180)
            .accessibilityIdentifier(context.id("decrease"))
            VStack(spacing: Tokens.Spacing.xxs) {
                Image(systemName: "thermometer.medium")
                    .font(.title)
                    .foregroundStyle(.secondary)
                    .symbolEffect(.bounce, value: effects ? nozzle : 0)
                    .accessibilityHidden(true)
                Text("\(nozzle) °C").font(.title2.monospacedDigit()).contentTransition(.numericText(value: Double(nozzle)))
                Text(context.text("Nozzle")).font(.footnote).foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
            Button {
                nozzle += 5
            } label: {
                Label(context.text("Hotter"), systemImage: "plus").labelStyle(.iconOnly)
                    .frame(width: Tokens.Size.hitTarget, height: Tokens.Size.hitTarget)
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.circle)
            .disabled(nozzle >= 260)
            .accessibilityIdentifier(context.id("increase"))
        }
        .paced(.forge(duration: Tokens.Motion.Duration.quick), value: nozzle)
        .sensoryFeedback(trigger: nozzle) { old, new in new > old ? .increase : .decrease }
    }
}

extension SensoryFeedbackStage {
    /// A tick at each of the fan's levels as the slider passes it.
    var level: some View {
        VStack(spacing: Tokens.Spacing.m) {
            Image(systemName: "fan")
                .font(.largeTitle)
                .foregroundStyle(.secondary)
                .symbolEffect(.bounce, value: effects ? Int(fan / 25) : 0)
                .accessibilityHidden(true)
            Text(context.text("Part fan \(Int(fan)) %"))
                .font(.title3.monospacedDigit())
            Slider(value: $fan, in: 0...100, step: 25) {
                Text(context.text("Part fan"))
            } minimumValueLabel: {
                Text(context.text("Off"))
            } maximumValueLabel: {
                Text(context.text("Full"))
            }
            .accessibilityIdentifier(context.id("fan"))
        }
        .sensoryFeedback(.levelChange, trigger: fan)
    }

    /// The model snaps to the plate's center as it passes, with a tap to say it's lined up.
    var alignment: some View {
        let centered = offset == 110
        return VStack(spacing: Tokens.Spacing.m) {
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: Tokens.Radius.m)
                        .fill(Tokens.Color.Canvas.background)
                    Rectangle()
                        .fill(centered ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary.opacity(0.4)))
                        .frame(width: centered ? 2 : 1)
                        .frame(maxHeight: .infinity)
                        .offset(x: geometry.size.width / 2)
                    Image(systemName: "cube.fill")
                        .font(.title)
                        .foregroundStyle(Samples.models[2].color)
                        .position(x: geometry.size.width * offset / 220, y: geometry.size.height / 2)
                }
            }
            .frame(height: Tokens.Size.hitTarget * 2.5)
            .accessibilityHidden(true)
            Text(centered ? context.text("Centered on the plate") : context.text("X \(Int(offset)) mm"))
                .font(.footnote.monospacedDigit())
                .foregroundStyle(.secondary)
            Slider(value: $offset, in: 0...220, step: 1) {
                Text(context.text("Position"))
            }
            .accessibilityIdentifier(context.id("position"))
            .onChange(of: offset) { _, new in
                if abs(new - 110) <= 6, new != 110 { offset = 110 }
            }
        }
        .sensoryFeedback(.alignment, trigger: centered) { _, new in new }
    }

    /// One haptic as heating starts and another as it stops.
    var startStop: some View {
        VStack(spacing: Tokens.Spacing.m) {
            Image(systemName: heating ? "flame.fill" : "flame")
                .font(.largeTitle)
                .foregroundStyle(heating ? AnyShapeStyle(Color(Tokens.Brand.Temperature.stop4)) : AnyShapeStyle(.secondary))
                .contentTransition(.symbolEffect(.replace))
                .accessibilityHidden(true)
            Text(heating ? context.text("Heating the nozzle to \(ListSamples.celsius(215))") : context.text("Nozzle off"))
                .font(.subheadline)
            Button(heating ? context.text("Stop Heating") : context.text("Start Heating"),
                   systemImage: heating ? "stop.fill" : "play.fill") {
                heating.toggle()
            }
            .buttonStyle(.bordered)
            .accessibilityIdentifier(context.id("heat"))
        }
        .sensoryFeedback(trigger: heating) { _, new in new ? .start : .stop }
    }
}

/// A button whose symbol bounces each time it's pressed, so a haptic shows in the Simulator.
private struct FeedbackButton: View {
    let title: String
    let systemImage: String
    let color: Color
    @Binding var count: Int
    let effects: Bool
    let id: String

    var body: some View {
        Button {
            count += 1
        } label: {
            VStack(spacing: Tokens.Spacing.s) {
                Image(systemName: systemImage)
                    .font(.title)
                    .foregroundStyle(color)
                    .symbolEffect(.bounce, value: effects ? count : 0)
                Text(title).font(.footnote).lineLimit(2).multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, minHeight: Tokens.Size.hitTarget * 2)
        }
        .buttonStyle(.bordered)
        .accessibilityIdentifier(id)
    }
}

// MARK: - Progress feedback

extension FeedbackAndTeachingEntries {
    static let progressFeedback = GalleryEntry(
        id: "native.feedback-progress", name: "Progress feedback",
        summary: "A long task in progress, with Cancel, and what happens when it ends.",
        group: .feedbackAndTeaching, layer: .native,
        variants: [Variant("row", "In a row"), Variant("bar", "In the bottom bar"), Variant("finished", "Finished")],
        states: [.full, .loading, .error],
        controls: [.textLength, .toggle("live", "Advance on the stage", true)],
        rules: [21, 22, 24, 39, 42],
        builtFrom: ["ProgressView(value:total:label:currentValueLabel:)", "ProgressView()", "Button(role: .cancel)",
                    ".safeAreaInset(edge: .bottom)", "ContentUnavailableView", ".sensoryFeedback(.success, trigger:)"],
        usedIn: ["Upload to printer", "Slicing", "Importing a model", "Object Capture reconstruction"],
        whenToUse: "Work that takes more than a few seconds and that people may want to stop: an upload, a slice, an import. Show it where the result will appear, with what's happening in words, the amount done, and Cancel. When it ends, say how it ended and offer the next step.",
        whenNotToUse: "Not a spinner over everything that blocks the page, and not for work that takes a moment (a spinner in place is enough). Don't ask before canceling something that's easy to start again.",
        motion: "The bar fills as the work goes on; when it ends the row swaps to its outcome in place. With Reduce Motion the bar steps and the swap is instant.",
        snippet: """
        ProgressView(value: upload.sent, total: upload.size) {
            Text("Uploading tower.3mf")
        } currentValueLabel: {
            Text("\\(upload.sent, format: .byteCount(style: .file)) of \\(upload.size, format: .byteCount(style: .file))")
        }
        Button("Cancel", role: .cancel) { upload.cancel() }
        """,
        stage: .screen
    ) { context in
        ProgressFeedbackStage(context: context)
            .id(context.variant)
    }
}

private struct ProgressFeedbackStage: View {
    enum Phase: Equatable { case running, canceled, done }

    let context: EntryContext
    @Environment(\.isGalleryThumbnail) private var isThumbnail
    @Environment(\.isGallerySnapshot) private var isSnapshot
    @State private var sent: Double
    @State private var phase: Phase
    @State private var retrying = false

    private static let size = 18_400_000.0

    init(context: EntryContext) {
        self.context = context
        let finished = context.variant == "finished"
        _sent = State(initialValue: finished ? Self.size : Self.size * 0.42)
        _phase = State(initialValue: finished ? .done : .running)
    }

    private var preparing: Bool { context.state == .loading || retrying }
    private var failed: Bool { context.state == .error && !retrying }
    private var live: Bool {
        !isThumbnail && !isSnapshot && context.flag("live") && context.state == .full && phase == .running
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if context.variant != "bar" { status }
                } header: {
                    Text(context.text("Ender 3 Pro"))
                }
                Section(context.text("Queue")) {
                    ForEach(Samples.models.prefix(3)) { model in
                        Label(context.text(model.name), systemImage: model.systemImage)
                    }
                }
            }
            .navigationTitle(context.text("Send to Printer"))
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom) {
                if context.variant == "bar" {
                    status
                        .padding(Tokens.Spacing.l)
                        .glassEffect(.regular, in: .rect(cornerRadius: Tokens.Radius.xl))
                        .padding(.horizontal, Tokens.Spacing.l)
                        .padding(.bottom, Tokens.Spacing.s)
                }
            }
        }
        .sensoryFeedback(.success, trigger: phase) { _, new in new == .done }
        .task(id: live) {
            guard live else { return }
            while !Task.isCancelled, sent < Self.size {
                try? await Task.sleep(for: .milliseconds(120))
                sent = min(Self.size, sent + Self.size * 0.006)
            }
            if sent >= Self.size { phase = .done }
        }
        .task(id: retrying) {
            guard retrying else { return }
            try? await Task.sleep(for: .seconds(1.2))
            retrying = false
        }
    }

    private var bytes: String {
        "\(Int64(sent).formatted(.byteCount(style: .file))) of \(Int64(Self.size).formatted(.byteCount(style: .file)))"
    }

    @ViewBuilder private var status: some View {
        if preparing {
            LabeledContent {
                ProgressView()
            } label: {
                Text(context.text("Uploading tower.3mf"))
                Text(context.text("Preparing the file…"))
            }
            .accessibilityIdentifier(context.id("preparing"))
        } else if failed {
            VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                Label(context.text("Upload failed: Ender 3 Pro went offline at 42 %."), systemImage: "exclamationmark.triangle.fill")
                Button(context.text("Retry")) { retrying = true }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier(context.id("retry"))
            }
        } else {
            switch phase {
            case .running:
                VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                    ProgressView(value: sent, total: Self.size) {
                        Text(context.text("Uploading tower.3mf"))
                    } currentValueLabel: {
                        Text(bytes).monospacedDigit()
                    }
                    .accessibilityIdentifier(context.id("progress"))
                    Button(context.text("Cancel"), role: .cancel) { phase = .canceled }
                        .buttonStyle(.bordered)
                        .accessibilityIdentifier(context.id("cancel"))
                }
            case .canceled:
                VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                    Label(context.text("Upload canceled. Nothing was sent to the printer."), systemImage: "xmark.circle")
                    Button(context.text("Start Again")) {
                        sent = 0
                        phase = .running
                    }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier(context.id("restart"))
                }
            case .done:
                VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                    Label(context.text("Uploaded tower.3mf to Ender 3 Pro."), systemImage: "checkmark.circle.fill")
                    Button(context.text("Start Print")) {}
                        .buttonStyle(.borderedProminent)
                        .accessibilityIdentifier(context.id("start"))
                }
            }
        }
    }
}

// MARK: - Banners and toasts

extension FeedbackAndTeachingEntries {
    static let banners = GalleryEntry(
        id: "native.banners", name: "Banners and toasts",
        summary: "A short message over the page, with Undo or Retry, that doesn't block it.",
        group: .feedbackAndTeaching, layer: .native,
        variants: [Variant("undo", "Undo after removing"), Variant("status", "Status banner"), Variant("toast", "Toast")],
        states: [.full],
        controls: [.textLength],
        rules: [21, 22, 33, 39, 42],
        builtFrom: [".safeAreaInset(edge:)", ".glassEffect(_:in:)", ".transition(.move(edge:))", "Label", "Button"],
        usedIn: ["Print queue (Undo)", "Printer (offline)", "Send to Printer (sent)"],
        whenToUse: "News that needs no answer: Undo after a removal that's easy to take back (instead of asking first, rule 21), a status that holds for the whole page (offline, showing what Thingforge knew last), or a toast that confirms something finished.",
        whenNotToUse: "Not for anything that needs a decision (an alert), not for errors on one field (say it by the field), and never more than one at a time. Never the only place a result is shown.",
        motion: "A banner slides in from its edge and fades away; a toast rises, stays a few seconds and fades. With Reduce Motion they fade.",
        snippet: """
        List { … }
            .safeAreaInset(edge: .bottom) {
                if let removed {
                    UndoBanner("Removed \\(removed.name)") { restore(removed) }
                }
            }
        """,
        stage: .screen
    ) { context in
        BannersStage(context: context)
            .id(context.variant)
    }
}

private struct BannersStage: View {
    let context: EntryContext
    @Environment(\.presentsOnAppear) private var presentsOnAppear
    @Environment(\.isGallerySnapshot) private var isSnapshot
    @Environment(\.forgeMotion) private var motion
    @State private var queue = ListSamples.items(5)
    @State private var removed: ListsUndoBanner.Removal?
    @State private var offline = false
    @State private var toast = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(queue) { item in
                        ListsModelRow(item: item, context: context)
                            .swipeActions {
                                Button(context.text("Remove"), systemImage: "trash", role: .destructive) { remove(item) }
                            }
                    }
                } footer: {
                    Text(footer)
                }
            }
            .navigationTitle(context.text("Queue"))
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button(context.text("Show Again"), systemImage: "arrow.counterclockwise") { show() }
                        .accessibilityIdentifier(context.id("show"))
                }
            }
            .safeAreaInset(edge: .top) {
                ZStack {
                    if offline {
                        ListsBanner(title: context.text("Offline. Showing what Thingforge knew last."), systemImage: "wifi.slash",
                                    actionTitle: context.text("Retry"), actionID: context.id("retry")) {
                            offline = false
                        }
                        .padding(.top, Tokens.Spacing.s)
                        .transition(motion.reduced ? .opacity : .move(edge: .top).combined(with: .opacity))
                    }
                }
                .paced(.forge(), value: offline)
            }
            .safeAreaInset(edge: .bottom) {
                switch context.variant {
                case "undo":
                    ListsUndoBanner(context: context, removal: $removed) { removal in
                        withAnimation { queue.insert(removal.item, at: min(removal.index, queue.count)) }
                    }
                case "toast":
                    ZStack {
                        if toast {
                            ListsBanner(title: context.text("Sent tower.3mf to Ender 3 Pro"), systemImage: "checkmark.circle.fill")
                                .fixedSize(horizontal: true, vertical: false)
                                .transition(motion.reduced ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                                .accessibilityIdentifier(context.id("toast"))
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .paced(.forge(), value: toast)
                default:
                    EmptyView()
                }
            }
        }
        .task(id: toast) {
            guard toast, !isSnapshot else { return }
            try? await Task.sleep(for: .seconds(4))
            if !Task.isCancelled { toast = false }
        }
        .onAppear { if presentsOnAppear { show() } }
    }

    private var footer: String {
        switch context.variant {
        case "status": context.text("A status banner stays while the page is out of date.")
        case "toast": context.text("A toast confirms and goes by itself after a few seconds.")
        default: context.text("Swipe a print left to remove it; Undo brings it back.")
        }
    }

    private func show() {
        switch context.variant {
        case "status": offline = true
        case "toast": toast = true
        default:
            if let item = queue.last { remove(item) }
        }
    }

    private func remove(_ item: ListSampleItem) {
        guard let index = queue.firstIndex(of: item) else { return }
        withAnimation { _ = queue.remove(at: index) }
        removed = ListsUndoBanner.Removal(item: item, index: index, title: item.name(context))
    }
}

private extension View {
    /// A tip as its own row: the tip draws its own background, so the list's row background
    /// and insets would put a card inside a card.
    func tipRow() -> some View {
        listRowBackground(Color.clear).listRowInsets(EdgeInsets())
    }
}
