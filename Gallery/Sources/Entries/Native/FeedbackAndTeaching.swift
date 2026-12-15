// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import TipKit

/// The native entries in this group: iOS's own controls, as Apple ships them (`docs/gallery.md`).
enum FeedbackAndTeachingEntries {
    static let all: [GalleryEntry] = [tips, contentUnavailable, placeholders, sensoryFeedback]

    static let tips = GalleryEntry(
        id: "native.tips", name: "Tips",
        summary: "Teaches one control, once, where it is.",
        group: .feedbackAndTeaching, layer: .native,
        variants: [Variant("inline", "Inline"), Variant("popover", "Popover"), Variant("action", "With an action")],
        states: [.full],
        controls: [.textLength],
        rules: [27, 23, 39],
        builtFrom: ["TipKit", "Tip", "TipView", ".popoverTip", "Tips.Action", "tip.invalidate(reason:)", "tip.resetEligibility()"],
        usedIn: ["Library (Filters)", "Printer (Pin a print)", "The plate (Measure)", "The Gallery's environment bar"],
        whenToUse: "A feature people would miss and would value, shown when it's within reach: touch and hold a model, swipe to pin a print, the plate's Measure tool.",
        whenNotToUse: "Steps needed to finish a task (put them in the page or a footer), errors, or promotions. Never more than one at a time.",
        motion: "An inline tip expands into place and pushes the content down; a popover tip grows from its control. Both collapse back when closed. With Reduce Motion they fade.",
        snippet: """
        struct PinPrintsTip: Tip {
            var title: Text { Text("Pin your favourite prints") }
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
        variants: [Variant("custom", "On a tab root"), Variant("search", "Search"), Variant("sheet", "In a sheet")],
        states: [.empty, .full],
        controls: [.textLength, .toggle("action", "Action", true)],
        rules: [22, 23, 5],
        builtFrom: ["ContentUnavailableView", "ContentUnavailableView.search(text:)", ".overlay", ".searchable",
                    ".buttonStyle(.bordered)"],
        usedIn: ["Printer with no printers", "Library with no models", "Search with no results", "Captures"],
        whenToUse: "Any page or list with nothing to show: no printers yet, no results for a search, nothing captured.",
        whenNotToUse: "A page that's still loading (placeholders), or a failure (say what happened and offer Retry).",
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
        summary: "Loading keeps the layout: grey shapes where the content will be.",
        group: .feedbackAndTeaching, layer: .native,
        variants: [Variant("rows", "Rows"), Variant("cards", "Cards"), Variant("known", "Keep what's known")],
        states: [.loading, .full],
        controls: [.textLength, .count("rows", "Rows", 1...8, initial: 4)],
        rules: [22, 39, 44],
        builtFrom: [".redacted(reason: .placeholder)", ".unredacted()", "List", "LazyVGrid"],
        usedIn: ["Printer while it connects", "Discover while results load", "Library on first open"],
        whenToUse: "While data you know the shape of is on its way: printer status, model cards, search results.",
        whenNotToUse: "Work that takes a while and has progress (a progress bar), or an empty result (an empty state).",
        motion: "The grey shapes cross-fade into the real content in the same place; nothing moves. With Reduce Motion it swaps at once.",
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
                   Variant("steps", "Increase & decrease")],
        states: [.full, .disabled],
        controls: [.toggle("effects", "Symbol effects", true)],
        rules: [38, 39, 42, 43],
        builtFrom: [".sensoryFeedback(_:trigger:)", ".sensoryFeedback(trigger:_:)", ".symbolEffect(.bounce, value:)"],
        usedIn: ["Print finished", "Upload failed", "Temperature steppers", "Pickers", "The capture shutter"],
        whenToUse: "Confirming an outcome the person waited for (a print sent, a slice done), a change of selection, or a value stepping up or down.",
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
        PinPrintsTip(titleText: context.text("Pin your favourite prints"),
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

    private var current: any Tip {
        switch context.variant {
        case "popover": measure
        case "action": supports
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
                case "popover":
                    EmptyView()
                default:
                    TipView(pin)
                        .accessibilityIdentifier(context.id("tip"))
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
        default: printers
        }
    }

    /// Centred on a tab root, with the one action that fills it (rule 22), tinted (rule 23).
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
                default: rows
                }
            }
            .paced(.forge(), value: loading)
            .navigationTitle(context.text(context.variant == "cards" ? "Discover" : "Printers"))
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

    private var effects: Bool { context.flag("effects") }

    var body: some View {
        VStack(spacing: Tokens.Spacing.l) {
            Group {
                switch context.variant {
                case "impact": impact
                case "selection": selection
                case "steps": steps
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
