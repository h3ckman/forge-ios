// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension NavigationEntries {
    static let splitView = GalleryEntry(
        id: "native.split-view", name: "Sidebar and split view",
        summary: "Columns side by side on iPad that fold into a stack on iPhone.",
        group: .navigation, layer: .native,
        variants: [
            Variant("two-columns", "Two Columns", platforms: [.iPad], note: """
                iPad only. In a compact window, as on every iPhone, NavigationSplitView collapses its columns \
                into one navigation stack by design; On iPhone shows it.
                """),
            Variant("three-columns", "Three Columns", platforms: [.iPad], note: """
                iPad only. In a compact window the three columns collapse into one stack of three pages.
                """),
            Variant("collapsed", "On iPhone", platforms: [.iPhone], note: """
                On iPhone, NavigationSplitView collapses to a stack by design: the sidebar is the first page, \
                and choosing a row pushes its detail. The same code gives the columns on iPad; never build a \
                second layout for the phone.
                """),
            Variant("sidebar-adaptable", "Tabs as a Sidebar", note: """
                On iPhone the tabs stay a tab bar; the sidebar's sections and sidebar-only tabs appear on iPad.
                """),
        ],
        states: [.full, .empty],
        controls: [.textLength],
        rules: [3, 4, 7],
        builtFrom: ["NavigationSplitView", "List(selection:)", "TabView", ".tabViewStyle(.sidebarAdaptable)", "TabSection",
                    ".tabPlacement(.sidebarOnly)", ".tabViewSidebarBottomBar"],
        usedIn: ["Printer on iPad", "Library on iPad", "The app's shell on iPad"],
        whenToUse: "When a list and what's selected in it belong on screen together in a wide window: printers and the live printer, folders and models. The sidebar-adaptable tab bar gives the app's tabs a sidebar with sections.",
        whenNotToUse: "For a one-level page, or in place of the tab bar. On iPhone it becomes a stack by itself; never build a second layout for it.",
        motion: "Columns slide in and out from the leading edge; collapsed on iPhone, selecting a row pushes the next column. With Reduce Motion they fade.",
        snippet: """
        NavigationSplitView {
            List(printers, selection: $printer) { PrinterRow($0) }
        } detail: {
            PrinterPage(printer)
        }
        """,
        stage: .screen, backdrop: .plain, branchesAtRegularWidth: true
    ) { context in
        SplitViewStage(context: context)
            .id("\(context.variant).\(context.state.rawValue)")
    }
}

private struct SplitViewStage: View {
    let context: EntryContext

    var body: some View {
        switch context.variant {
        case "three-columns": ThreeColumns(context: context)
        case "sidebar-adaptable": AdaptableTabs(context: context)
        // A compact size class collapses the columns, live in Try It on iPad too.
        // Nothing selected, so the collapsed stack starts on its first page, the sidebar.
        case "collapsed": TwoColumns(context: context, selection: nil).environment(\.horizontalSizeClass, .compact)
        default: TwoColumns(context: context)
        }
    }
}

private struct NoPrinters: View {
    var body: some View {
        ContentUnavailableView {
            Label("No Printers", systemImage: "printer")
        } description: {
            Text("Add a printer to watch and control it here.")
        } actions: {
            Button("Add Printer") {}.buttonStyle(.borderedProminent).tint(.accentFill)
        }
    }
}

private struct TwoColumns: View {
    let context: EntryContext
    @State private var selection: Samples.Printer.ID?
    @State private var column = NavigationSplitViewColumn.sidebar

    init(context: EntryContext, selection: Samples.Printer.ID? = Samples.printers.first?.id) {
        self.context = context
        _selection = State(initialValue: selection)
    }

    var body: some View {
        NavigationSplitView(preferredCompactColumn: $column) {
            Group {
                if context.state == .empty {
                    NoPrinters()
                } else {
                    List(Samples.printers, selection: $selection) { printer in
                        NavigationEntries.PrinterRow(printer: printer, context: context)
                    }
                    .accessibilityIdentifier(context.id("sidebar"))
                }
            }
            .navigationTitle(Text(context.text("Printers")))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Add Printer", systemImage: "plus") {}
                }
            }
        } detail: {
            if let printer = Samples.printers.first(where: { $0.id == selection }), context.state != .empty {
                NavigationStack {
                    NavigationEntries.PrinterDetail(printer: printer, context: context)
                }
            } else {
                ContentUnavailableView(context.text("Select a Printer"), systemImage: "printer")
            }
        }
    }
}

private struct ThreeColumns: View {
    let context: EntryContext
    @State private var printer: Samples.Printer.ID? = Samples.printers.first?.id
    @State private var print: Samples.Print.ID? = Samples.prints.first?.id
    @State private var column = NavigationSplitViewColumn.sidebar

    var body: some View {
        NavigationSplitView(preferredCompactColumn: $column) {
            Group {
                if context.state == .empty {
                    NoPrinters()
                } else {
                    List(Samples.printers, selection: $printer) { printer in
                        NavigationEntries.PrinterRow(printer: printer, context: context)
                    }
                }
            }
            .navigationTitle(Text(context.text("Printers")))
        } content: {
            Group {
                if context.state == .empty || printer == nil {
                    ContentUnavailableView(context.text("No Prints"), systemImage: "clock",
                                           description: Text(context.text("A printer's prints appear here.")))
                } else {
                    List(Samples.prints, selection: $print) { item in
                        PrintRow(item: item, context: context)
                    }
                    .accessibilityIdentifier(context.id("content"))
                }
            }
            .navigationTitle(Text(context.text("Prints")))
        } detail: {
            if let item = Samples.prints.first(where: { $0.id == print }), context.state != .empty {
                List {
                    Section {
                        LabeledContent(context.text("Model"), value: context.text(item.model))
                        LabeledContent(context.text("Printer"), value: context.text(item.printer))
                        LabeledContent(context.text("Time"), value: NavigationEntries.duration(item.minutes))
                        LabeledContent(context.text("Date"), value: item.date)
                    }
                    Section {
                        Button(context.text("Print Again"), systemImage: "arrow.clockwise") {}
                    }
                }
                .navigationTitle(Text(context.text(item.model)))
                .navigationSubtitle(Text(outcomeText(item.outcome)))
            } else {
                ContentUnavailableView(context.text("Select a Print"), systemImage: "clock")
            }
        }
    }

    private func outcomeText(_ outcome: Samples.Print.Outcome) -> String {
        switch outcome {
        case .done: context.text("Done")
        case .failed: context.text("Failed")
        case .canceled: context.text("Canceled")
        }
    }
}

/// A print in the prints column: its outcome's symbol, the model, and when. On the selected
/// row's accent (`backgroundProminence` is `.increased`) the symbol and the detail take the
/// row's own foreground, as Mail's selected message does, so they stay legible.
private struct PrintRow: View {
    let item: Samples.Print
    let context: EntryContext
    @Environment(\.backgroundProminence) private var prominence

    private var isProminent: Bool { prominence == .increased }

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(context.text(item.model))
                Text(context.text("\(item.date) · \(NavigationEntries.duration(item.minutes))"))
                    .font(.subheadline)
                    .foregroundStyle(isProminent ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
            }
        } icon: {
            Image(systemName: symbol)
                .foregroundStyle(isProminent ? AnyShapeStyle(.primary) : color)
        }
    }

    private var symbol: String {
        switch item.outcome {
        case .done: "checkmark.circle.fill"
        case .failed: "exclamationmark.triangle.fill"
        case .canceled: "xmark.circle.fill"
        }
    }

    private var color: AnyShapeStyle {
        switch item.outcome {
        case .done: AnyShapeStyle(.green)
        case .failed: AnyShapeStyle(.red)
        case .canceled: AnyShapeStyle(.secondary)
        }
    }
}

/// The app's tabs as a sidebar with sections on iPad, and a tab bar on iPhone.
private struct AdaptableTabs: View {
    enum Destination: Hashable {
        case tab(NavigationEntries.ShellTab)
        case folder(String)
        case printer(Samples.Printer.ID)
    }

    let context: EntryContext
    @State private var selection: Destination = .tab(.library)
    @State private var query = ""
    private let folders = [("minis", "Minis", "figure.stand"), ("household", "Household", "house"),
                           ("workshop", "Workshop", "wrench.and.screwdriver")]

    var body: some View {
        TabView(selection: $selection) {
            Tab(context.text("Discover"), systemImage: "sparkles", value: Destination.tab(.discover)) {
                page(.discover)
            }
            Tab(context.text("Create"), systemImage: "cube", value: Destination.tab(.create)) {
                page(.create)
            }
            Tab(context.text("Library"), systemImage: "books.vertical", value: Destination.tab(.library)) {
                page(.library)
            }
            Tab(context.text("Printer"), systemImage: "printer", value: Destination.tab(.printer)) {
                page(.printer)
            }
            Tab(value: Destination.tab(.search), role: .search) {
                page(.search)
            }
            TabSection {
                ForEach(folders, id: \.0) { folder in
                    Tab(context.text(folder.1), systemImage: folder.2, value: Destination.folder(folder.0)) {
                        NavigationStack {
                            NavigationEntries.LibraryList(context: context, count: context.state == .empty ? 0 : 4)
                                .navigationTitle(Text(context.text(folder.1)))
                        }
                    }
                    .tabPlacement(.sidebarOnly)
                }
            } header: {
                Text(context.text("Folders"))
            }
            .sectionActions {
                Button(context.text("New Folder"), systemImage: "folder.badge.plus") {}
            }
            .defaultSectionExpansion(.expanded)
            if context.state != .empty {
                TabSection {
                    ForEach(Samples.printers.prefix(3)) { printer in
                        Tab(context.text(printer.name), systemImage: "printer", value: Destination.printer(printer.id)) {
                            NavigationStack {
                                NavigationEntries.PrinterDetail(printer: printer, context: context)
                            }
                        }
                        .tabPlacement(.sidebarOnly)
                    }
                } header: {
                    Text(context.text("Printers"))
                }
            }
        }
        .tabViewStyle(.sidebarAdaptable)
        .modifier(ShellSearchField(place: .tabView, text: $query, prompt: Text(context.text("Models, printers, prints"))))
        .searchTabInOwnCircle()
        .tabViewSidebarBottomBar {
            Button(context.text("Settings"), systemImage: "gearshape") {}
        }
        .accessibilityIdentifier(context.id("tabs"))
    }

    private func page(_ tab: NavigationEntries.ShellTab) -> some View {
        var options = NavigationEntries.ShellOptions()
        options.empty = context.state == .empty
        return NavigationEntries.ShellPage(tab: tab, context: context, options: options)
    }
}
