// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// The native entries in this group: iOS's own controls, as Apple ships them (`docs/ui/gallery.md`).
/// Each entry and its stage live in `Navigation/`; the pieces they share (Thingforge's tabs,
/// sample rows and pages) are nested here so their names stay inside the group.
enum NavigationEntries {
    static let all: [GalleryEntry] = [
        tabBar, tabBarChoice, splitView, navigationBar, toolbars, search,
        keyboardShortcuts, hoverEffects, windowSizes,
    ]
}

extension NavigationEntries {
    /// Thingforge's tabs (`docs/conventions/ui.md` rule 4).
    enum ShellTab: String, CaseIterable, Hashable, Identifiable {
        case discover, create, library, printer, search

        var id: String { rawValue }

        /// The tab's name as sample words, so the Language switch reaches it.
        var title: String {
            switch self {
            case .discover: "Discover"
            case .create: "Create"
            case .library: "Library"
            case .printer: "Printer"
            case .search: "Search"
            }
        }

        var systemImage: String {
            switch self {
            case .discover: "sparkles"
            case .create: "cube"
            case .library: "books.vertical"
            case .printer: "printer"
            case .search: "magnifyingglass"
            }
        }

        init(sample: String) {
            self = Self.allCases.first { $0.title == sample } ?? .discover
        }
    }

    /// How the tab bar is set up on a stage.
    struct ShellOptions {
        /// Search in its own circle (`Tab(role: .search)`), or a plain fifth tab.
        var searchInCircle = true
        var printerBadge = false
        var printAccessory = false
        var minimizesOnScroll = false
        var empty = false
        var libraryCount = 8
    }

    /// Thingforge's shell: the five tabs, each a navigation stack with a large title and a page
    /// of sample content.
    struct ShellTabView: View {
        let context: EntryContext
        let options: ShellOptions
        @State private var selection: ShellTab
        @State private var search = ""

        init(context: EntryContext, options: ShellOptions, selection: ShellTab) {
            self.context = context
            self.options = options
            _selection = State(initialValue: selection)
        }

        var body: some View {
            if options.minimizesOnScroll {
                withSearch(tabs).minimizesTabBarOnScroll()
            } else {
                withSearch(tabs)
            }
        }

        /// The Search tab in its own circle, which turns into the field: the tab view's field at
        /// compact width, the search page's at regular width (`SearchFieldPlace`).
        @ViewBuilder private func withSearch(_ tabs: some View) -> some View {
            if options.searchInCircle {
                tabs.modifier(ShellSearchField(place: .tabView, text: $search, prompt: Text(context.text("Models, printers, prints"))))
                    .searchTabInOwnCircle()
            } else {
                tabs
            }
        }

        private var tabs: some View {
            TabView(selection: $selection) {
                Tab(context.text(ShellTab.discover.title), systemImage: ShellTab.discover.systemImage, value: ShellTab.discover) {
                    ShellPage(tab: .discover, context: context, options: options)
                }
                Tab(context.text(ShellTab.create.title), systemImage: ShellTab.create.systemImage, value: ShellTab.create) {
                    ShellPage(tab: .create, context: context, options: options)
                }
                Tab(context.text(ShellTab.library.title), systemImage: ShellTab.library.systemImage, value: ShellTab.library) {
                    ShellPage(tab: .library, context: context, options: options)
                }
                Tab(context.text(ShellTab.printer.title), systemImage: ShellTab.printer.systemImage, value: ShellTab.printer) {
                    ShellPage(tab: .printer, context: context, options: options)
                }
                .badge(options.printerBadge ? Text(verbatim: "!") : nil)
                if options.searchInCircle {
                    Tab(value: ShellTab.search, role: .search) {
                        ShellPage(tab: .search, context: context, options: options)
                    }
                } else {
                    Tab(context.text(ShellTab.search.title), systemImage: ShellTab.search.systemImage, value: ShellTab.search) {
                        ShellPage(tab: .search, context: context, options: options)
                    }
                }
            }
            .statusAccessory(isEnabled: options.printAccessory) {
                Button {
                    selection = .printer
                } label: {
                    AccessoryStatus(systemImage: "printer.fill", title: Text(context.text("tower.3mf")),
                                    detail: Text(context.text("42% · 1 h 12 min left")),
                                    inlineDetail: Text(context.text("42%")), progress: 0.42)
                }
                .accessibilityIdentifier(context.id("accessory"))
            }
            .accessibilityIdentifier(context.id("tabs"))
        }
    }

    /// One tab's page: a navigation stack with a large title, Settings in the toolbar (rule 4),
    /// and sample content, or the page's empty state (rules 5 and 22).
    struct ShellPage: View {
        let tab: ShellTab
        let context: EntryContext
        let options: ShellOptions
        @State private var query = ""

        private static let minimizeHint: LocalizedStringKey =
            "Scroll down: the tab bar shrinks to the open tab, and the print status moves inline beside it. Scroll back up to bring it back."

        var body: some View {
            NavigationStack {
                searchField(content)
                    .navigationTitle(Text(context.text(tab.title)))
                    .navigationBarTitleDisplayMode(.large)
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Settings", systemImage: "gearshape") {}
                                .accessibilityIdentifier(context.id("settings"))
                        }
                    }
            }
        }

        @ViewBuilder private var content: some View {
            if options.empty && tab != .create {
                emptyState
            } else {
                switch tab {
                case .discover: DiscoverList(context: context)
                case .create: CreateList(context: context, showsDrafts: !options.empty)
                case .library: LibraryList(context: context, count: options.libraryCount,
                                           hint: options.minimizesOnScroll ? Self.minimizeHint : nil)
                case .printer: PrinterList(context: context, failedPrint: options.printerBadge)
                case .search: SearchHome(context: context)
                }
            }
        }

        @ViewBuilder private var emptyState: some View {
            switch tab {
            case .discover:
                ContentUnavailableView {
                    Label(context.text("Nothing to Discover Yet"), systemImage: "sparkles")
                } description: {
                    Text(context.text("Featured models appear here when you're online."))
                }
            case .library:
                ContentUnavailableView {
                    Label(context.text("No Models Yet"), systemImage: "books.vertical")
                } description: {
                    Text(context.text("Models you scan, make or import appear here."))
                } actions: {
                    Button(context.text("Import a File")) {}.buttonStyle(.borderedProminent).tint(.accentFill)
                }
            case .printer:
                ContentUnavailableView {
                    Label(context.text("No Printer"), systemImage: "printer")
                } description: {
                    Text(context.text("Add a printer to watch and control its prints, or export G-code without one."))
                } actions: {
                    Button(context.text("Add Printer")) {}.buttonStyle(.borderedProminent).tint(.accentFill)
                }
            case .search, .create:
                ContentUnavailableView {
                    Label(context.text("Search Thingforge"), systemImage: "magnifyingglass")
                } description: {
                    Text(context.text("Find models, printers, prints and settings."))
                }
            }
        }

        /// A plain Search tab carries its own field. In its own circle, the search page carries it
        /// at regular width only (`SearchFieldPlace`).
        @ViewBuilder private func searchField(_ page: some View) -> some View {
            if tab == .search && options.searchInCircle {
                page.modifier(ShellSearchField(place: .page, text: $query, prompt: Text(context.text("Models, printers, prints"))))
            } else if tab == .search {
                page.searchable(text: $query, prompt: Text(context.text("Models, printers, prints")))
            } else {
                page
            }
        }
    }

    /// Where a link in the shell's lists goes. Each list is its stack's root, here and on the
    /// other navigation stages, so each one declares the destination.
    fileprivate enum ShellRoute: Hashable {
        case model(Samples.Model)
        case printer(Samples.Printer)
        case create(String)
    }

    private struct ShellDestination: View {
        let route: ShellRoute
        let context: EntryContext

        var body: some View {
            switch route {
            case .model(let model): ModelDetail(model: model, context: context)
            case .printer(let printer): PrinterDetail(printer: printer, context: context)
            case .create(let title): Text(context.text(title)).navigationTitle(Text(context.text(title)))
            }
        }
    }

    private struct DiscoverList: View {
        let context: EntryContext

        var body: some View {
            List {
                Section {
                    ScrollView(.horizontal) {
                        HStack(spacing: Tokens.Spacing.m) {
                            ForEach(Samples.models.prefix(4)) { model in
                                FeaturedCard(model: model, context: context)
                            }
                        }
                        .scrollTargetLayout()
                    }
                    .scrollIndicators(.hidden)
                    .scrollTargetBehavior(.viewAligned)
                    .listRowInsets(EdgeInsets(top: Tokens.Spacing.s, leading: Tokens.Spacing.l,
                                              bottom: Tokens.Spacing.s, trailing: Tokens.Spacing.l))
                    .listRowBackground(Color.clear)
                } header: {
                    Text(context.text("Featured"))
                }
                Section {
                    ForEach(Samples.models.dropFirst(4)) { model in
                        NavigationLink(value: ShellRoute.model(model)) {
                            ModelRow(model: model, context: context)
                        }
                    }
                } header: {
                    Text(context.text("New this week"))
                }
            }
            .navigationDestination(for: ShellRoute.self) { ShellDestination(route: $0, context: context) }
        }
    }

    /// A featured model in Discover's shelf.
    private struct FeaturedCard: View {
        let model: Samples.Model
        let context: EntryContext
        @ScaledMetric(relativeTo: .subheadline) private var width = 150.0

        var body: some View {
            VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                Image(systemName: model.systemImage)
                    .font(.largeTitle)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 96)
                    .background(model.color.gradient, in: .rect(cornerRadius: Tokens.Radius.l))
                Text(context.text(model.name)).font(.subheadline.weight(.semibold)).lineLimit(2, reservesSpace: true)
                Text(context.text(model.license)).font(.caption).foregroundStyle(.secondary)
            }
            .frame(width: width)
            .accessibilityElement(children: .combine)
        }
    }

    private struct CreateList: View {
        let context: EntryContext
        let showsDrafts: Bool

        var body: some View {
            List {
                Section {
                    CreateRow(title: "Scan an Object", detail: "Walk around it with the camera", systemImage: "camera.viewfinder",
                              color: .pink, context: context)
                    CreateRow(title: "Generate a Part", detail: "Boxes, hooks, brackets from a few numbers",
                              systemImage: "wand.and.sparkles", color: .purple, context: context)
                    CreateRow(title: "Sketch a Shape", detail: "Draw it, then pull it into 3D", systemImage: "pencil.and.outline",
                              color: .orange, context: context)
                    CreateRow(title: "Import a File", detail: "STL, 3MF, OBJ or STEP", systemImage: "square.and.arrow.down",
                              color: .blue, context: context)
                } header: {
                    Text(context.text("Start something"))
                }
                if showsDrafts {
                    Section {
                        ForEach(Samples.models.suffix(2)) { model in
                            NavigationLink(value: ShellRoute.model(model)) {
                                ModelRow(model: model, context: context)
                            }
                        }
                    } header: {
                        Text(context.text("Drafts"))
                    }
                }
            }
            .navigationDestination(for: ShellRoute.self) { ShellDestination(route: $0, context: context) }
        }
    }

    private struct CreateRow: View {
        let title: String
        let detail: String
        let systemImage: String
        let color: Color
        let context: EntryContext

        var body: some View {
            NavigationLink(value: ShellRoute.create(title)) {
                HStack(spacing: Tokens.Spacing.m) {
                    IconTile(systemImage: systemImage, color: color)
                    VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                        Text(context.text(title))
                        Text(context.text(detail)).font(.subheadline).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    struct LibraryList: View {
        let context: EntryContext
        let count: Int
        /// A note above the list, for stages that need a gesture to show what they do.
        var hint: LocalizedStringKey?

        var body: some View {
            List {
                if let hint {
                    Section {
                        Label {
                            Text(hint)
                        } icon: {
                            Image(systemName: "hand.draw")
                        }
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    }
                }
                Section {
                    ForEach(0..<count, id: \.self) { index in
                        let model = Samples.models[index % Samples.models.count]
                        NavigationLink(value: ShellRoute.model(model)) {
                            ModelRow(model: model, context: context,
                                     suffix: index < Samples.models.count ? nil : " \(index / Samples.models.count + 1)")
                        }
                    }
                } header: {
                    Text(context.text("Recent"))
                }
            }
            .navigationDestination(for: ShellRoute.self) { ShellDestination(route: $0, context: context) }
        }
    }

    struct PrinterList: View {
        let context: EntryContext
        var failedPrint = false

        var body: some View {
            List {
                if failedPrint {
                    Section {
                        Label {
                            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                                Text(context.text("Spiral vase failed")).fontWeight(.semibold)
                                Text(context.text("Studio MK4 · the nozzle clogged after 41 min")).font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.red)
                        }
                    }
                }
                Section {
                    ForEach(Samples.printers) { printer in
                        NavigationLink(value: ShellRoute.printer(printer)) {
                            PrinterRow(printer: printer, context: context)
                        }
                    }
                } header: {
                    Text(context.text("Printers"))
                }
            }
            .navigationDestination(for: ShellRoute.self) { ShellDestination(route: $0, context: context) }
        }
    }

    private struct SearchHome: View {
        let context: EntryContext

        var body: some View {
            List {
                Section {
                    ForEach(["benchy", "gridfinity", "PETG"], id: \.self) { recent in
                        Label(context.text(recent), systemImage: "clock.arrow.circlepath")
                    }
                } header: {
                    Text(context.text("Recent searches"))
                }
                Section {
                    Label(context.text("Models"), systemImage: "cube")
                    Label(context.text("Printers"), systemImage: "printer")
                    Label(context.text("Prints"), systemImage: "clock")
                    Label(context.text("Filaments"), systemImage: "circle.dotted.circle")
                } header: {
                    Text(context.text("Browse"))
                }
            }
        }
    }

    /// A model: its art as an icon tile, its name, and what printing it takes.
    struct ModelRow: View {
        let model: Samples.Model
        let context: EntryContext
        var suffix: String?
        @Environment(\.dynamicTypeSize) private var typeSize

        var body: some View {
            // The tile goes above the words at the accessibility sizes, so a name never breaks mid-word.
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: Tokens.Spacing.s))
                                                      : AnyLayout(HStackLayout(spacing: Tokens.Spacing.m))
            return layout {
                IconTile(systemImage: model.systemImage, color: model.color)
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                    Text(context.text(model.name) + (suffix ?? ""))
                    Text(context.text("\(model.material) · \(model.grams) g · \(NavigationEntries.duration(model.minutes))"))
                        .font(.subheadline).foregroundStyle(.secondary)
                }
            }
        }
    }

    /// A printer: its tile, name and live state in words (rule 42: never color alone).
    struct PrinterRow: View {
        let printer: Samples.Printer
        let context: EntryContext
        @Environment(\.dynamicTypeSize) private var typeSize

        var body: some View {
            // The tile goes above the words at the accessibility sizes, so a name never breaks mid-word.
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: Tokens.Spacing.s))
                                                      : AnyLayout(HStackLayout(spacing: Tokens.Spacing.m))
            return layout {
                IconTile(systemImage: printer.systemImage, color: printer.color)
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                    Text(context.text(printer.name))
                    Text(NavigationEntries.status(of: printer, context: context))
                        .font(.subheadline).foregroundStyle(.secondary)
                }
            }
        }
    }

    struct ModelDetail: View {
        let model: Samples.Model
        let context: EntryContext
        /// The title when it isn't the model's name, such as a long one for the Text control.
        var title: String?
        @ScaledMetric(relativeTo: .largeTitle) private var heroSize = 72.0

        var body: some View {
            List {
                Section {
                    Image(systemName: model.systemImage)
                        .font(.system(size: heroSize))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 180)
                        .background(model.color.gradient, in: .rect(cornerRadius: Tokens.Radius.l))
                        .listRowInsets(EdgeInsets())
                        .accessibilityHidden(true)
                }
                Section {
                    LabeledContent(context.text("Author"), value: context.text(model.author))
                    LabeledContent(context.text("License"), value: model.license)
                    LabeledContent(context.text("Material"), value: context.text(model.material))
                    LabeledContent(context.text("Filament"), value: "\(model.grams) g")
                    LabeledContent(context.text("Print time"), value: NavigationEntries.duration(model.minutes))
                }
            }
            .navigationTitle(Text(title ?? context.text(model.name)))
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    struct PrinterDetail: View {
        let printer: Samples.Printer
        let context: EntryContext

        var body: some View {
            List {
                if let job = printer.job {
                    Section {
                        LabeledContent(context.text("Job"), value: job)
                        ProgressView(value: printer.progress) {
                            Text(context.text("Progress"))
                        } currentValueLabel: {
                            Text(printer.progress, format: .percent.precision(.fractionLength(0)))
                        }
                        if let left = printer.minutesLeft {
                            LabeledContent(context.text("Time left"), value: NavigationEntries.duration(left))
                        }
                    } header: {
                        Text(context.text("Print"))
                    }
                }
                Section {
                    LabeledContent(context.text("Nozzle"), value: "\(printer.nozzle)\u{00A0}°C")
                    LabeledContent(context.text("Bed"), value: "\(printer.bed)\u{00A0}°C")
                } header: {
                    Text(context.text("Temperatures"))
                }
                Section {
                    LabeledContent(context.text("Model"), value: context.text(printer.model))
                    LabeledContent(context.text("Connection"), value: printer.connector)
                } header: {
                    Text(context.text("About"))
                }
            }
            .navigationTitle(Text(context.text(printer.name)))
            .navigationSubtitle(Text(NavigationEntries.status(of: printer, context: context)))
        }
    }

    /// A printer's state in a few words: "Printing · 42%".
    static func status(of printer: Samples.Printer, context: EntryContext) -> String {
        let percent = Int((printer.progress * 100).rounded())
        switch printer.state {
        case .printing: return context.text("Printing · \(percent)%")
        case .heating: return context.text("Heating · nozzle \(printer.nozzle)\u{00A0}°C")
        case .paused: return context.text("Paused · \(percent)%")
        case .idle: return context.text("Ready")
        case .done: return context.text("Done")
        case .error: return context.text("Needs attention")
        case .offline: return context.text("Offline")
        }
    }

    /// "1 h 12 min" from minutes.
    static func duration(_ minutes: Int) -> String {
        Duration.seconds(minutes * 60).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))
    }
}

/// Where a search tab's field lives, by size class, as Apple pairs them: at compact width on the
/// tab view, which the search tab in its own circle (`.searchTabSelection`) turns into the field;
/// at regular width on the Search page, in its bar's drawer, so no other tab shows one. One of the
/// two places carries it, never both (SWIFTUI-49).
enum SearchFieldPlace {
    case tabView, page

    func carries(in sizeClass: UserInterfaceSizeClass?) -> Bool {
        (sizeClass == .compact) == (self == .tabView)
    }

    /// Where the field goes when this place carries it.
    var placement: SearchFieldPlacement {
        self == .tabView ? .automatic : .navigationBarDrawer(displayMode: .always)
    }
}

/// A shell's search field in one of its two places (`SearchFieldPlace`), with or without tokens:
/// the one helper the Gallery's shells, its own root and the Search entry share.
struct ShellSearchField<Tokens: RandomAccessCollection & RangeReplaceableCollection, TokenLabel: View>: ViewModifier
where Tokens.Element: Identifiable {
    let place: SearchFieldPlace
    @Binding var text: String
    /// Nil for a field without tokens.
    let tokens: Binding<Tokens>?
    let prompt: Text
    let token: (Tokens.Element) -> TokenLabel
    @Environment(\.horizontalSizeClass) private var sizeClass

    /// A field with tokens, each drawn by `token`.
    init(place: SearchFieldPlace, text: Binding<String>, tokens: Binding<Tokens>, prompt: Text,
         @ViewBuilder token: @escaping (Tokens.Element) -> TokenLabel) {
        self.place = place
        _text = text
        self.tokens = tokens
        self.prompt = prompt
        self.token = token
    }

    func body(content: Content) -> some View {
        if !place.carries(in: sizeClass) {
            content
        } else if let tokens {
            content.searchable(text: $text, tokens: tokens, placement: place.placement, prompt: prompt, token: token)
        } else {
            content.searchable(text: $text, placement: place.placement, prompt: prompt)
        }
    }
}

extension ShellSearchField where Tokens == [NoSearchToken], TokenLabel == EmptyView {
    /// A field without tokens.
    init(place: SearchFieldPlace, text: Binding<String>, prompt: Text) {
        self.place = place
        _text = text
        tokens = nil
        self.prompt = prompt
        token = { _ in EmptyView() }
    }
}

/// The token type of a field without tokens.
struct NoSearchToken: Identifiable {
    let id: Never
}
