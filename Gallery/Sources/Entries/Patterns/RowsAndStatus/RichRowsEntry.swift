// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension RowsAndStatusPatternEntries {
    static let richRows = GalleryEntry(
        id: "kit.rich-rows", name: "Rich Rows",
        summary: "Rows that show what a thing is at a glance, so lists aren't boring. All take swipe actions and context menus.",
        group: .listsAndRows, layer: .pattern, status: .needsReview,
        variants: [Variant("all", "Every Kind"), Variant("top-result", "Top Result"), Variant("stat", "Stat"),
                   Variant("progress", "Progress"), Variant("media", "Media"), Variant("icon-tile", "Icon Tile"),
                   Variant("ranked", "Ranked"), Variant("status", "Status"), Variant("expandable", "Expandable"),
                   Variant("card", "Card in a List")],
        states: [.full, .empty, .loading],
        controls: [.textLength, .items, .toggle("live", "Live values", true)],
        rules: [10, 19, 21, 22, 35, 36, 42, 43, 44, 47],
        builtFrom: ["List", "TopResultRow", "StatRow", "ProgressRow", "MediaRow", "IconTileRow", "RankedRow", "StatusRow",
                    "ImageCardRow", ".listCardRow()", ".listRowBackground(_:)", ".listRowInsets(_:)",
                    ".listSectionSpacing(_:)", "DisclosureGroup", "NavigationLink(value:)", "Group(subviews:)", ".swipeActions(edge:)", ".contextMenu",
                    "Sparkline", "PrinterStateBadge", "FlowLayout", "Label + LabelStyle (chips)", ".printingPlaceholder(isLoading:)", "ContentStateView"],
        usedIn: ["Library", "Printer", "Discover", "Settings", "Search"],
        whenToUse: "A list of things people tell apart by more than a name: models by their picture and material, printers by their state, jobs by their progress, results by rank. Pick the one kind that says the most about the thing.",
        whenNotToUse: "Plain settings and values: a LabeledContent row says it with less. A grid of pictures to choose from: use cards. Never mix many kinds in one section; one kind per section reads as a list.",
        motion: "Live values roll in place and bars and sparklines ease to new values; an expandable row opens with the list's own animation; swipe actions and context menus are the system's. With Reduce Motion the values land at once.",
        snippet: """
        List(prints) { job in
            ProgressRow(Text(job.name), subtitle: Text(job.printer), progress: job.progress,
                        timeLeft: Text(job.timeLeft), isPaused: job.isPaused,
                        onPauseResume: { job.toggle() }) {
                ModelArt(job.model)
            }
            .swipeActions { Button("Cancel", systemImage: "xmark", role: .destructive) { … } }
            .contextMenu { … }
        }
        """,
        stage: .fill(minHeight: 420),
        added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        RichRowsStage(context: context)
    }
}

private struct RichRowsStage: View {
    let context: EntryContext
    @State private var print = PrintSimulation.sample(.printing)
    @State private var heating = PrintSimulation.sample(.heating)
    @State private var paused: Set<String> = ["bambu"]
    @State private var pinned: Set<String> = []
    @State private var removed: Set<String> = []
    @State private var confirmsRemoval = false
    @State private var removalCandidate: String?
    @ScaledMetric(relativeTo: .largeTitle) private var cardSymbolSize = Tokens.Spacing.xxxl
    @Environment(\.forgeMotion) private var motion

    private var isLoading: Bool { context.state == .loading }
    private var models: [Samples.Model] { Array(context.models.filter { !removed.contains($0.id) }.prefix(count)) }
    private var count: Int { max(context.itemCount, context.variant == "all" ? 2 : 0) }
    private var isEmpty: Bool { context.state == .empty || count == 0 }

    var body: some View {
        NavigationStack {
            Group {
                if isEmpty {
                    ContentStateView(.empty(ContentMessage(
                        Text(context.text("No Models Yet")), systemImage: "cube",
                        description: Text(context.text("Models you add from Files, Discover or Create show here.")),
                        action: ContentMessage.Action(Text(context.text("Add Models")), systemImage: "plus") {}))) {
                        EmptyView()
                    }
                } else {
                    list
                }
            }
            .navigationTitle(context.text("Library"))
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: RowRoute.self) { route in
                Text(context.text(route.title)).font(.title).navigationTitle(context.text(route.title))
            }
        }
        .rowsAndStatusTicker(context.flag("live") && context.state == .full, id: context.variant) {
            print.tick()
            heating.tick()
            if heating.isWarm { heating = .sample(.heating) }
        }
        .formsStageHeight(context.variant == "all" ? 900 : 480)
        .confirmationDialog(Text(context.text("Remove this model?")), isPresented: $confirmsRemoval, titleVisibility: .visible,
                            presenting: removalCandidate) { id in
            Button(context.text("Remove from Library"), role: .destructive) {
                withAnimation(motion.resolveMovement(.forge())) { _ = removed.insert(id) }
            }
        } message: { _ in
            Text(context.text("Its files stay in the projects folder."))
        }
        .accessibilityIdentifier(context.id("list"))
    }

    private func askToRemove(_ id: String) {
        removalCandidate = id
        confirmsRemoval = true
    }

    private var list: some View {
        List {
            switch context.variant {
            case "top-result":
                Section(context.text("Top Result")) { topResult }
                Section(context.text("Models")) { mediaRows }
            case "stat": Section(context.text("This Week")) { statRows }
            case "progress": Section(context.text("Printing Now")) { progressRows }
            case "media": Section(context.text("Recently Added")) { mediaRows }
            case "icon-tile": iconTileSections
            case "ranked": Section(context.text("Most Printed")) { rankedRows }
            case "status": Section(context.text("Printers")) { statusRows }
            case "expandable": Section(context.text("History")) { expandableRows }
            case "card": cardSections()
            default:
                Section(context.text("Top Result")) { topResult }
                Section(context.text("Printing Now")) { rows(limit: 2) { progressRows } }
                Section(context.text("Printers")) { statusRows }
                Section(context.text("This Week")) { rows(limit: 2) { statRows } }
                Section(context.text("Recently Added")) { mediaRows }
                cardSections(limit: 1)
            }
        }
        .paced(value: removed, moves: true)
    }

    /// The first `limit` of `content`'s rows.
    private func rows(limit: Int, @ViewBuilder _ content: () -> some View) -> some View {
        Group(subviews: content()) { rows in
            ForEach(rows.prefix(limit)) { $0 }
        }
    }

    // MARK: Top result

    @ViewBuilder private var topResult: some View {
        if let model = models.first {
            TopResultRow(Text(context.text(model.name)), subtitle: Text(context.text("\(model.author) · \(model.license)")),
                         kind: Text(context.text("Model"))) {
                RowsAndStatusArt(systemImage: model.systemImage, color: model.color, font: .largeTitle)
            } action: {
                Button(context.text("Open"), systemImage: "arrow.up.forward.app") {}.actionButton(.primary)
            }
            .modelActions(model, context: context, pinned: $pinned, remove: { askToRemove(model.id) })
            .printingPlaceholder(isLoading: isLoading)
        }
    }

    // MARK: Stat

    /// Each stat row, with its swipe action and menu.
    @ViewBuilder private var statRows: some View {
        let grams = Samples.gramsPerDay.map { Double($0.grams) }
        let nozzle = RowsAndStatusFormat.degrees(print.nozzle, context)
        Group {
            StatRow(Text(context.text("Nozzle on \(Samples.printers[0].name)")), value: Text(verbatim: nozzle.digits),
                    unit: Text(verbatim: nozzle.unit), trend: MetricTrend(.steady, Text(context.text("Holding at target"))),
                    history: print.nozzleHistory, tint: Color(Tokens.Color.Printer.heating), rolling: nozzle.number)
            StatRow(Text(context.text("Filament used")), value: Text(verbatim: context.number(grams.reduce(0, +))),
                    unit: Text(verbatim: "g"), trend: MetricTrend(.up, Text(context.text("+12% on last week"))),
                    history: grams, tint: Color(Tokens.Color.Data.all[2]))
            StatRow(Text(context.text("Prints finished")), value: Text(verbatim: context.number(21)),
                    trend: MetricTrend(.down, Text(context.text("2 fewer than last week"))),
                    history: [4, 5, 2, 3, 6, 2, 1], tint: Color(Tokens.Color.Data.all[0]))
            StatRow(Text(context.text("Success rate")), value: Text(RowsAndStatusFormat.percent(0.91, context)),
                    trend: MetricTrend(.steady, Text(context.text("Same as usual"))),
                    history: [0.88, 0.9, 0.86, 0.93, 0.91, 0.92, 0.91], tint: Color(Tokens.Color.Job.done))
        }
        .swipeActions(edge: .trailing) {
            Button(context.text("Hide"), systemImage: "eye.slash") {}
        }
        .contextMenu {
            Button(context.text("Show History"), systemImage: "chart.xyaxis.line") {}
            Button(context.text("Hide"), systemImage: "eye.slash") {}
        }
        .printingPlaceholder(isLoading: isLoading)
    }

    // MARK: Progress

    @ViewBuilder private var progressRows: some View {
        let jobs: [(id: String, model: Samples.Model, printer: Samples.Printer, progress: Double, seconds: Int)] = [
            ("ender", Samples.models[1], Samples.printers[0], print.progress, print.secondsLeft),
            ("bambu", Samples.models[4], Samples.printers[3], 0.77, 1_080),
            ("voron", Samples.models[3], Samples.printers[1], 0.12, 7_200),
        ]
        ForEach(jobs.prefix(max(1, min(count, jobs.count))), id: \.id) { job in
            let isPaused = paused.contains(job.id)
            ProgressRow(Text(context.text(job.model.name)), subtitle: Text(context.text(job.printer.name)),
                        progress: job.progress,
                        timeLeft: Text(context.text(isPaused ? "Paused" : "\(RowsAndStatusFormat.duration(seconds: job.seconds, context)) left")),
                        isPaused: isPaused,
                        onPauseResume: { togglePause(job.id) }) {
                RowsAndStatusArt(systemImage: job.model.systemImage, color: job.model.color)
            }
            .swipeActions(edge: .leading) {
                Button(isPaused ? context.text("Resume") : context.text("Pause"), systemImage: isPaused ? "play.fill" : "pause.fill") {
                    togglePause(job.id)
                }
                .tint(isPaused ? Color(Tokens.Color.Job.inProgress) : Color(Tokens.Color.Job.paused))
            }
            .swipeActions(edge: .trailing) {
                Button(context.text("Cancel"), systemImage: "xmark", role: .destructive) {}
            }
            .contextMenu {
                Button(isPaused ? context.text("Resume") : context.text("Pause"), systemImage: isPaused ? "play.fill" : "pause.fill") {
                    togglePause(job.id)
                }
                Button(context.text("Open Printer"), systemImage: "printer") {}
                Divider()
                Button(context.text("Cancel Print"), systemImage: "xmark", role: .destructive) {}
            }
            .printingPlaceholder(isLoading: isLoading)
            .sensoryFeedback(.impact(weight: .medium), trigger: isPaused)
        }
    }

    private func togglePause(_ id: String) {
        if paused.contains(id) { paused.remove(id) } else { paused.insert(id) }
    }

    // MARK: Media

    private var mediaRows: some View {
        ForEach(models.dropFirst(context.variant == "top-result" ? 1 : 0)) { model in
            NavigationLink(value: RowRoute(title: model.name)) {
                MediaRow(Text(context.text(model.name)), subtitle: Text(context.text(model.author)),
                         chips: [
                            RowChip(id: "material", title: Text(context.text(model.material)), systemImage: "circle.fill", tint: model.color),
                            RowChip(id: "time", title: Text(RowsAndStatusFormat.duration(seconds: model.minutes * 60, context)),
                                    systemImage: "clock"),
                            RowChip(id: "grams", title: Text(verbatim: "\(context.number(Double(model.grams))) g"), systemImage: "scalemass"),
                            RowChip(id: "license", title: Text(verbatim: model.license), systemImage: "c.circle"),
                         ]) {
                    RowsAndStatusArt(systemImage: model.systemImage, color: model.color)
                }
            }
            .badge(pinned.contains(model.id) ? Text(Image(systemName: "pin.fill")) : nil)
            .modelActions(model, context: context, pinned: $pinned, remove: { askToRemove(model.id) })
            .printingPlaceholder(isLoading: isLoading)
        }
    }

    // MARK: Icon tile

    @ViewBuilder private var iconTileSections: some View {
        Section {
            iconRow("Printers", value: context.number(Double(context.printers.count)), "printer.fill", .blue)
            iconRow("Filament", value: context.text("\(context.filaments.count) spools"), "circle.circle.fill", .orange)
            iconRow("Connectors", value: "Moonraker", "point.3.connected.trianglepath.dotted", .teal)
        }
        Section {
            iconRow("Notifications", value: context.text("On"), "bell.badge.fill", .red)
            iconRow("Units", value: "\(context.conditions.length == .millimeters ? "mm" : "in"), \(RowsAndStatusFormat.degrees(0, context).unit)",
                    "ruler.fill", .indigo)
            iconRow("AI", value: context.text("On this iPhone"), "sparkles", .purple)
        }
        Section {
            iconRow("Privacy", value: nil, "hand.raised.fill", .blue)
            iconRow("About Thingforge", value: nil, "info.circle.fill", .gray)
        }
    }

    private func iconRow(_ title: String, value: String?, _ systemImage: String, _ color: Color) -> some View {
        NavigationLink(value: RowRoute(title: title)) {
            IconTileRow(Text(context.text(title)), value: value.map { Text(context.text($0)) }, systemImage: systemImage, color: color)
        }
        .swipeActions(edge: .trailing) {
            Button(context.text("Pin"), systemImage: "pin") {}.tint(.orange)
        }
        .contextMenu {
            Button(context.text("Open"), systemImage: "arrow.right.circle") {}
            Button(context.text("Pin to Top"), systemImage: "pin") {}
        }
        .printingPlaceholder(isLoading: isLoading)
    }

    // MARK: Ranked

    private var rankedRows: some View {
        ForEach(Array(models.enumerated()), id: \.element.id) { index, model in
            RankedRow(rank: index + 1, Text(context.text(model.name)),
                      subtitle: Text(context.text("Printed \(max(1, 14 - index * 3)) times · \(model.material)"))) {
                RowsAndStatusArt(systemImage: model.systemImage, color: model.color)
            } trailing: {
                Button(context.text("Print"), systemImage: "printer") {}
                    .labelStyle(.iconOnly)
                    .actionButton(.secondary)
            }
            .modelActions(model, context: context, pinned: $pinned, remove: { askToRemove(model.id) })
            .printingPlaceholder(isLoading: isLoading)
        }
    }

    // MARK: Status

    private var statusRows: some View {
        ForEach(context.printers.prefix(max(count, 3))) { printer in
            NavigationLink(value: RowRoute(title: printer.name)) {
                statusRow(printer)
            }
            .swipeActions(edge: .leading) {
                if printer.state == .printing {
                    Button(context.text("Pause"), systemImage: "pause.fill") {}.tint(Color(Tokens.Color.Job.paused))
                }
            }
            .swipeActions(edge: .trailing) {
                Button(context.text("Open in Browser"), systemImage: "safari") {}.tint(.blue)
            }
            .contextMenu {
                Button(context.text("Open Printer"), systemImage: "printer") {}
                Button(context.text("Open in Browser"), systemImage: "arrow.up.right") {}
                if printer.state == .printing {
                    Divider()
                    Button(context.text("Pause"), systemImage: "pause.fill") {}
                }
            }
            .printingPlaceholder(isLoading: isLoading)
        }
    }

    private func statusRow(_ printer: Samples.Printer) -> some View {
        let state = PrinterStateBadge.State(rawValue: printer.state.rawValue) ?? .idle
        let detail: (text: Text?, number: Double?) = switch state {
        case .printing where printer.id == "ender":
            (Text(RowsAndStatusFormat.percent(print.progress, context)), print.progress)
        case .printing, .paused:
            (Text(RowsAndStatusFormat.percent(printer.progress, context)), printer.progress)
        case .heating where printer.id == "voron":
            (Text(verbatim: context.temperature(heating.nozzle)), heating.nozzle)
        default: (nil, nil)
        }
        let line: String = switch state {
        case .printing, .paused: printer.job.map { "\($0) · \(printer.connector)" } ?? printer.connector
        case .heating: printer.job.map { "\($0) · \(printer.connector)" } ?? printer.connector
        case .offline: "Last seen 12 min ago"
        default: "\(printer.model) · \(printer.connector)"
        }
        return StatusRow(Text(context.text(printer.name)), detail: Text(context.text(line)), state: state,
                         stateDetail: detail.text, rolling: detail.number) {
            IconTile(systemImage: printer.systemImage, color: printer.color)
        }
    }

    // MARK: Expandable

    private var expandableRows: some View {
        ForEach(context.prints.prefix(max(count, 1))) { entry in
            HistoryRow(startsExpanded: entry.id == "p1") {
                LabeledContent(context.text("Printer"), value: context.text(entry.printer))
                LabeledContent(context.text("Time"), value: RowsAndStatusFormat.duration(seconds: entry.minutes * 60, context))
                LabeledContent(context.text("Date"), value: context.date(entry.date))
                Button(context.text("Print Again"), systemImage: "arrow.clockwise") {}
            } label: {
                Label {
                    Text(context.text(entry.model))
                    Text(context.text(outcomeWord(entry.outcome)))
                } icon: {
                    Image(systemName: outcomeSymbol(entry.outcome))
                        .foregroundStyle(outcomeColor(entry.outcome))
                }
            }
            .swipeActions(edge: .trailing) {
                Button(context.text("Delete"), systemImage: "trash", role: .destructive) {}
            }
            .contextMenu {
                Button(context.text("Print Again"), systemImage: "arrow.clockwise") {}
                Divider()
                Button(context.text("Delete from History"), systemImage: "trash", role: .destructive) {}
            }
            .printingPlaceholder(isLoading: isLoading)
        }
    }

    private func outcomeWord(_ outcome: Samples.Print.Outcome) -> String {
        switch outcome {
        case .done: "Finished"
        case .failed: "Failed"
        case .canceled: "Canceled"
        }
    }

    private func outcomeSymbol(_ outcome: Samples.Print.Outcome) -> String {
        switch outcome {
        case .done: "checkmark.circle.fill"
        case .failed: "exclamationmark.triangle.fill"
        case .canceled: "xmark.circle.fill"
        }
    }

    private func outcomeColor(_ outcome: Samples.Print.Outcome) -> Color {
        switch outcome {
        case .done: Color(Tokens.Color.Job.done)
        case .failed: Color(Tokens.Color.Job.failed)
        case .canceled: Color(Tokens.Color.Printer.offline)
        }
    }

    // MARK: Card in a list

    @ViewBuilder private var cardRows: some View {
        ForEach(models) { model in
            ImageCardRow(Text(context.text(model.name)),
                         subtitle: Text(context.text("\(model.material) · \(model.grams) g · \(model.license)"))) {
                RowsAndStatusArt(systemImage: model.systemImage, color: model.color, font: .system(size: cardSymbolSize))
            } footer: {
                HStack {
                    Text(context.text("by \(model.author)")).font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Button(context.text("Open"), systemImage: "arrow.up.forward.app") {}.actionButton(.secondary)
                }
            }
            .listCardRow()
            .modelActions(model, context: context, pinned: $pinned, remove: { askToRemove(model.id) })
            .printingPlaceholder(isLoading: isLoading, in: .rect)
        }
    }

    /// Each card in a section of its own, so the list gives it its surface and shape.
    private func cardSections(limit: Int? = nil) -> some View {
        Group(subviews: cardRows) { cards in
            ForEach(Array(cards.prefix(limit ?? cards.count).enumerated()), id: \.element.id) { index, card in
                Group {
                    if index == 0 {
                        Section(context.text("Featured")) { card }
                    } else {
                        Section { card }
                    }
                }
                .listSectionSpacing(Tokens.Spacing.s)
            }
        }
    }
}

/// A history row that opens to its details and owns whether it's open.
private struct HistoryRow<Details: View, RowLabel: View>: View {
    @State private var isExpanded: Bool
    let details: Details
    let label: RowLabel

    init(startsExpanded: Bool = false, @ViewBuilder details: () -> Details, @ViewBuilder label: () -> RowLabel) {
        _isExpanded = State(initialValue: startsExpanded)
        self.details = details()
        self.label = label()
    }

    var body: some View {
        DisclosureGroup(isExpanded: $isExpanded) { details } label: { label }
    }
}

/// A row's page: the row's title, pushed as its own type so no other value in the stack lands here.
private struct RowRoute: Hashable {
    let title: String
}

private extension View {
    /// A model row's swipe actions and context menu: Pin on the leading edge, Remove (asking
    /// first, rule 21) on the trailing one, and the same in the menu with Print and Share.
    func modelActions(_ model: Samples.Model, context: EntryContext, pinned: Binding<Set<String>>,
                      remove: @escaping () -> Void) -> some View {
        let isPinned = pinned.wrappedValue.contains(model.id)
        let togglePin = {
            if isPinned { pinned.wrappedValue.remove(model.id) } else { pinned.wrappedValue.insert(model.id) }
        }
        return self
            .swipeActions(edge: .leading) {
                Button(isPinned ? context.text("Unpin") : context.text("Pin"), systemImage: isPinned ? "pin.slash" : "pin") { togglePin() }
                    .tint(.orange)
            }
            .swipeActions(edge: .trailing) {
                Button(context.text("Remove"), systemImage: "trash", role: .destructive) { remove() }
                Button(context.text("Print"), systemImage: "printer") {}.tint(.blue)
            }
            .contextMenu {
                Button(context.text("Print…"), systemImage: "printer") {}
                Button(isPinned ? context.text("Unpin") : context.text("Pin"), systemImage: isPinned ? "pin.slash" : "pin") { togglePin() }
                Button(context.text("Share…"), systemImage: "square.and.arrow.up") {}
                Divider()
                Button(context.text("Remove from Library"), systemImage: "trash", role: .destructive) { remove() }
            }
    }
}
