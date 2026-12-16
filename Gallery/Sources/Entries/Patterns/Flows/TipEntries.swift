// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import TipKit

extension FlowPatternEntries {
    static let tips = GalleryEntry(
        id: "kit.tips", name: "Tips",
        summary: "TipKit's tips: a popover at a control, inline in a list, with an action, in order, and when a rule says so.",
        group: .feedbackAndTeaching, layer: .pattern, status: .needsReview,
        variants: [
            Variant("popover", "Popover at a Control", note: "The tip points at Filter. Tapping Filter counts as reading it."),
            Variant("inline", "Inline in a List", note: "Content-level hint, in the list's flow, with only an X."),
            Variant("action", "With an Action", note: "The tip uses the printer's own numbers; Check the Nozzle opens the page and retires the tip."),
            Variant("ordered", "In Order", note: "A TipGroup: Filter, then Sort, then the swipe. Each waits for the one before to be read."),
            Variant("rule", "When a Rule Says So", note: "Slice three times with the same changes, and the tip offers to save them as a profile."),
        ],
        states: [.full],
        controls: [
            .textLength,
            .choice("look", "Look", ["iOS", "Compact"]),
            .toggle("rules", "Show when tips appear"),
        ],
        rules: [27, 36, 39, 43, 46],
        builtFrom: ["Tip", "TipView", ".popoverTip(_:arrowEdge:)", "TipGroup(.ordered)", "TipGroup.currentTip", "Tips.Action",
                    "@Parameter", "#Rule", "Tips.IgnoresDisplayFrequency", "Tip.invalidate(reason:)", ".forgeTipStyle()",
                    ".swipeActions"],
        usedIn: ["The first run of each tab", "Library filters", "Printer maintenance", "Slicing settings", "Plate tools"],
        whenToUse: """
            To teach one control, once, where it is: a popover tip pointing at it is the default (rule 27). An \
            inline tip for a hint about the content, with only an X, or one action that goes somewhere. Several \
            tips on a page come one at a time, in order (TipGroup), and a tip that only helps after a habit shows \
            up waits for a rule.
            """,
        whenNotToUse: """
            Anything the screen needs to say to be usable, a tour of a whole screen (a spotlight, rule 46), news \
            about an update (What's New), or a tip on a toolbar item: iOS 27 never presents those, so point at \
            content just under the bar (`toolbarTip`).
            """,
        motion: """
            TipKit's own: a popover grows from its arrow, an inline tip fades and the list makes room. When one \
            tip in a group is read, the next appears where it belongs. With Reduce Motion they fade.
            """,
        snippet: """
            struct FiltersTip: Tip {
                var title: Text { Text("Filter your library") }
                var message: Text? { Text("Show only PETG, or prints under an hour.") }
                var image: Image? { Image(systemName: "line.3.horizontal.decrease") }
            }
            @State private var tips = TipGroup(.ordered) { FiltersTip(); SortTip(); SwipeTip() }
            filterButton.popoverTip(tips.currentTip as? FiltersTip, arrowEdge: .top)
            """,
        stage: .screen, backdrop: .plain, added: "2026-12-15", changed: "2026-12-15"
    ) { context in
        TipsStage(context: context)
    }
}

// MARK: - The tips

/// Teaches the Filter button.
struct LibraryFiltersPopoverTip: Tip {
    let titleText: String
    let messageText: String
    var id: String { "gallery.kit.tips.filters" }
    var title: Text { Text(titleText) }
    var message: Text? { Text(messageText) }
    var image: Image? { Image(systemName: "line.3.horizontal.decrease") }
    var options: [any TipOption] { [Tips.IgnoresDisplayFrequency(true)] }
}

/// Teaches the Sort menu.
private struct LibrarySortTip: Tip {
    let titleText: String
    let messageText: String
    var id: String { "gallery.kit.tips.sort" }
    var title: Text { Text(titleText) }
    var message: Text? { Text(messageText) }
    var image: Image? { Image(systemName: "arrow.up.arrow.down") }
    var options: [any TipOption] { [Tips.IgnoresDisplayFrequency(true)] }
}

/// A hint about the rows: they swipe.
private struct SwipeToPrintTip: Tip {
    let titleText: String
    let messageText: String
    var id: String { "gallery.kit.tips.swipe" }
    var title: Text { Text(titleText) }
    var message: Text? { Text(messageText) }
    var image: Image? { Image(systemName: "hand.draw") }
    var options: [any TipOption] { [Tips.IgnoresDisplayFrequency(true)] }
}

/// The explainer with the printer's own numbers, and one action.
private struct NozzleHoursTip: Tip {
    let titleText: String
    let messageText: String
    let actionText: String
    var id: String { "gallery.kit.tips.nozzle" }
    var title: Text { Text(titleText) }
    var message: Text? { Text(messageText) }
    var image: Image? { Image(systemName: "wrench.and.screwdriver") }
    var actions: [Action] { [Action(id: "check", title: actionText)] }
    var options: [any TipOption] { [Tips.IgnoresDisplayFrequency(true)] }
}

/// Offers a profile once the same changes have been sliced three times.
private struct SaveProfileTip: Tip {
    @Parameter static var slices: Int = 0
    static let needed = 3

    let titleText: String
    let messageText: String
    let actionText: String
    var id: String { "gallery.kit.tips.profile" }
    var title: Text { Text(titleText) }
    var message: Text? { Text(messageText) }
    var image: Image? { Image(systemName: "square.and.arrow.down.on.square") }
    var actions: [Action] { [Action(id: "save", title: actionText)] }
    var rules: [Rule] { [#Rule(Self.$slices) { $0 >= 3 }] }
    var options: [any TipOption] { [Tips.IgnoresDisplayFrequency(true)] }
}

// MARK: - The stage

private struct TipsStage: View {
    let context: EntryContext
    @Environment(\.isGalleryThumbnail) private var isThumbnail
    @Environment(\.tintColor) private var tintColor
    @State private var group: TipGroup?
    @State private var shelf = "all"
    @State private var sort = "added"
    @State private var showsNozzle = false
    @State private var slices = 0
    @State private var saved = false
    @State private var printed: String?

    private enum Route: Hashable { case nozzle }

    // MARK: Tips, in the sample language

    private var filters: LibraryFiltersPopoverTip {
        LibraryFiltersPopoverTip(titleText: context.text("Filter your library"),
                                 messageText: context.text("Show only PETG, or prints under an hour.",
                                                           long: "Show only the models in PETG, or the ones that print in under an hour."))
    }

    private var sorter: LibrarySortTip {
        LibrarySortTip(titleText: context.text("Sort by print time"),
                       messageText: context.text("Put the quick prints first."))
    }

    private var swipe: SwipeToPrintTip {
        SwipeToPrintTip(titleText: context.text("Swipe to print"),
                        messageText: context.text("Swipe a model to the left to send it to your printer."))
    }

    private var nozzle: NozzleHoursTip {
        NozzleHoursTip(titleText: context.text("Your nozzle has printed 412 hours"),
                       messageText: context.text("Brass nozzles wear after about 500. Check it before the next long print."),
                       actionText: context.text("Check the Nozzle"))
    }

    private var profile: SaveProfileTip {
        SaveProfileTip(titleText: context.text("Save these settings"),
                       messageText: context.text("You've sliced with the same changes three times. Keep them as a profile."),
                       actionText: context.text("Save as a Profile"))
    }

    private var allTips: [any Tip] { [filters, sorter, swipe, nozzle, profile] }

    // MARK: Body

    var body: some View {
        NavigationStack {
            page
                .navigationDestination(for: Route.self) { _ in NozzlePage(context: context) }
                .navigationDestination(isPresented: $showsNozzle) { NozzlePage(context: context) }
                .stickyBar(.bottom) { resetBar }
        }
        .tipLook(context.choice("look"))
        .task(id: context.variant) { await reset() }
    }

    @ViewBuilder private var page: some View {
        switch context.variant {
        case "action": printerPage
        case "rule": slicingPage
        default: libraryPage
        }
    }

    /// Which tip of the group is showing, for the bottom bar: "Tip 2 of 3".
    private var groupPosition: Int? {
        guard let id = group?.currentTip?.id else { return nil }
        return [filters.id, sorter.id, swipe.id].firstIndex(of: id).map { $0 + 1 }
    }

    private var resetBar: some View {
        HStack(spacing: Tokens.Spacing.m) {
            if context.variant == "ordered" {
                Text(groupPosition.map { context.text("Tip \($0) of 3") } ?? context.text("All three read"))
                    .textRole(.caption)
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText())
            }
            Spacer(minLength: 0)
            Button { Task { await reset() } } label: {
                Label(context.text("Show the Tips Again"), systemImage: "arrow.counterclockwise")
            }
            .buttonStyle(.glass)
            .accessibilityIdentifier(context.id("reset"))
        }
        .padding(.horizontal, Tokens.Spacing.l)
        .padding(.bottom, Tokens.Spacing.s)
    }

    private func reset() async {
        guard !isThumbnail else { return }
        SaveProfileTip.slices = 0
        slices = 0
        saved = false
        printed = nil
        for tip in allTips { await tip.resetEligibility() }
        group = context.variant == "ordered" ? TipGroup(.ordered) { filters; sorter; swipe } : nil
    }

    // MARK: Library (popover, inline, ordered)

    private var popoverFilters: LibraryFiltersPopoverTip? {
        switch context.variant {
        case "popover": filters
        case "ordered": group?.currentTip as? LibraryFiltersPopoverTip
        default: nil
        }
    }

    private var popoverSort: LibrarySortTip? {
        context.variant == "ordered" ? group?.currentTip as? LibrarySortTip : nil
    }

    private var inlineSwipe: SwipeToPrintTip? {
        switch context.variant {
        case "inline": swipe
        case "ordered": group?.currentTip as? SwipeToPrintTip
        default: nil
        }
    }

    private var libraryPage: some View {
        List {
            if let inlineSwipe {
                TipView(inlineSwipe)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                    .accessibilityIdentifier(context.id("swipe-tip"))
            }
            if let printed {
                Section { Label(printed, systemImage: "checkmark.circle.fill").foregroundStyle(.secondary) }
            }
            Section(context.text("Recent")) {
                ForEach(sortedModels) { model in
                    KitEntries.ModelRow(model: model, context: context)
                        .swipeActions(edge: .trailing) {
                            Button { didPrint(model) } label: { Label(context.text("Print"), systemImage: "printer") }
                                .tint(tintColor)
                        }
                        .accessibilityAction(named: Text(context.text("Print"))) { didPrint(model) }
                }
            }
            rulesSection
        }
        .navigationTitle(context.text("Library"))
        .stickyBar {
            HStack(spacing: Tokens.Spacing.s) {
                HorizontalMenu(selection: $shelf) {
                    Text(context.text("All")).tag("all")
                    Label { Text(context.text("Models")) } icon: { Image(systemName: "cube") }.tag("models")
                    Label { Text(context.text("Prints")) } icon: { Image(systemName: "printer") }.tag("prints")
                }
                Menu {
                    Picker(context.text("Sort By"), selection: $sort) {
                        Label(context.text("Date Added"), systemImage: "calendar").tag("added")
                        Label(context.text("Print Time"), systemImage: "clock").tag("time")
                        Label(context.text("Name"), systemImage: "textformat").tag("name")
                    }
                } label: {
                    Label(context.text("Sort"), systemImage: "arrow.up.arrow.down")
                        .labelStyle(.iconOnly)
                        .frame(minWidth: Tokens.Size.hitTarget, minHeight: Tokens.Size.hitTarget)
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .popoverTip(popoverSort, arrowEdge: .top)
                .accessibilityIdentifier(context.id("sort"))
                Button { filters.invalidate(reason: .actionPerformed) } label: {
                    Label(context.text("Filter"), systemImage: "line.3.horizontal.decrease")
                        .labelStyle(.iconOnly)
                        .frame(minWidth: Tokens.Size.hitTarget, minHeight: Tokens.Size.hitTarget)
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .popoverTip(popoverFilters, arrowEdge: .top)
                .padding(.trailing, Tokens.Spacing.l)
                .accessibilityIdentifier(context.id("filter"))
            }
        }
        .onChange(of: sort) { sorter.invalidate(reason: .actionPerformed) }
    }

    private var sortedModels: [Samples.Model] {
        let models = Array(context.models.prefix(8))
        switch sort {
        case "time": return models.sorted { $0.minutes < $1.minutes }
        case "name": return models.sorted { $0.name < $1.name }
        default: return models
        }
    }

    private func didPrint(_ model: Samples.Model) {
        printed = context.text("Sent \(model.name) to Studio MK4")
        swipe.invalidate(reason: .actionPerformed)
    }

    // MARK: Printer (action)

    private var printerPage: some View {
        let printer = Samples.printers[0]
        return List {
            Section {
                HStack(spacing: Tokens.Spacing.m) {
                    IconTile(systemImage: printer.systemImage, color: printer.color, size: .large)
                    VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                        Text(context.text(printer.name)).textRole(.header).font(.title3.bold())
                        PrinterStateBadge(.idle, detail: Text(verbatim: printer.connector))
                    }
                }
            }
            TipView(nozzle) { action in
                if action.id == "check" {
                    showsNozzle = true
                    nozzle.invalidate(reason: .actionPerformed)
                }
            }
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
            .accessibilityIdentifier(context.id("nozzle-tip"))
            Section(context.text("Maintenance")) {
                LabeledContent(context.text("Nozzle"), value: context.text("412 h · 0.4 mm brass"))
                LabeledContent(context.text("Belts"), value: context.text("Tensioned 3 weeks ago"))
                NavigationLink(context.text("Nozzle"), value: Route.nozzle)
            }
            rulesSection
        }
        .navigationTitle(context.text("Printer"))
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: Slicing (rule)

    private var slicingPage: some View {
        List {
            Section {
                LabeledContent(context.text("Layer height"), value: context.length(0.16, fractionDigits: 2))
                LabeledContent(context.text("Infill"), value: context.text("25% gyroid"))
                LabeledContent(context.text("Supports"), value: context.text("Tree, touching the plate"))
            } header: {
                Text(context.text("Your changes"))
            } footer: {
                Text(context.text("Changed from the Standard profile."))
            }
            TipView(profile) { action in
                if action.id == "save" {
                    saved = true
                    profile.invalidate(reason: .actionPerformed)
                }
            }
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
            .accessibilityIdentifier(context.id("profile-tip"))
            Section {
                Button {
                    slices += 1
                    SaveProfileTip.slices += 1
                } label: {
                    Label(context.text("Slice"), systemImage: "square.stack.3d.up")
                }
                .accessibilityIdentifier(context.id("slice"))
                Gauge(value: Double(min(slices, SaveProfileTip.needed)), in: 0...Double(SaveProfileTip.needed)) {
                    Text(context.text("Slices with these changes"))
                } currentValueLabel: {
                    Text(context.text("\(min(slices, SaveProfileTip.needed)) of \(SaveProfileTip.needed)"))
                        .monospacedDigit()
                }
                .gaugeStyle(.accessoryLinearCapacity)
                if saved {
                    Label(context.text("Saved as “PETG, fine, tree supports”"), systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
            } footer: {
                Text(context.text("The tip has a rule: it shows after the third slice, and not before."))
            }
            rulesSection
        }
        .navigationTitle(context.text("Slicing"))
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: Rules

    @ViewBuilder private var rulesSection: some View {
        if context.flag("rules") {
            Section(context.text("When tips appear")) {
                TipRuleRow(context: context, systemImage: "1.circle", title: "One at a time, in order",
                           detail: "A TipGroup shows the next tip only once the one before is read.")
                TipRuleRow(context: context, systemImage: "2.circle", title: "When it helps",
                           detail: "A rule holds a tip back until the habit it helps with shows up.")
                TipRuleRow(context: context, systemImage: "3.circle", title: "Where the thing is",
                           detail: "A popover points at its control; an inline tip sits in the content, with an X or one action.")
                TipRuleRow(context: context, systemImage: "4.circle", title: "Gone once read",
                           detail: "Closing it, or doing what it teaches, retires it for good.")
            }
        }
    }
}

private struct TipRuleRow: View {
    let context: EntryContext
    let systemImage: String
    let title: String
    let detail: String

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(context.text(title)).textRole(.header).font(.subheadline.weight(.semibold))
                Text(context.text(detail)).textRole(.caption).font(.footnote).foregroundStyle(.secondary)
            }
        } icon: {
            Image(systemName: systemImage).foregroundStyle(.tint)
        }
        .accessibilityElement(children: .combine)
    }
}

/// The page the nozzle tip's action opens.
private struct NozzlePage: View {
    let context: EntryContext

    var body: some View {
        List {
            Section {
                Gauge(value: 412, in: 0...500) {
                    Text(context.text("Hours on this nozzle"))
                } currentValueLabel: {
                    Text(verbatim: "412 h").monospacedDigit()
                }
                .gaugeStyle(.accessoryLinearCapacity)
                .tint(Gradient(colors: HeatScale.colors))
            } footer: {
                Text(context.text("About 500 hours is typical for brass with PLA; less with abrasive filaments."))
            }
            Section(context.text("Check")) {
                Label(context.text("Look for a flattened or widened tip"), systemImage: "magnifyingglass")
                Label(context.text("Print the calibration cube and measure a wall"), systemImage: "cube")
                Label(context.text("Replace it hot, at printing temperature"), systemImage: "flame")
            }
            Section {
                Button(context.text("I Replaced the Nozzle")) {}
            }
        }
        .navigationTitle(context.text("Nozzle"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

extension View {
    /// TipKit's own look, or Forge's compact style to compare against it.
    @ViewBuilder func tipLook(_ look: String) -> some View {
        if look == "Compact" {
            forgeTipStyle()
        } else {
            self
        }
    }
}
