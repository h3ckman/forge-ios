// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// Thingforge's tabs, as the scenes show them: Discover, Create, Library and Printer in the
/// floating tab bar with Search in its own circle (D-33, rule 4), a sidebar on iPad. One live
/// print runs through all of it: the Printer tab shows it, and the other tabs carry it in the
/// tab bar's accessory, which zooms open into the live camera (rule 6).
struct SceneShell: View {
    enum Destination: Hashable {
        case discover, create, library, printer, search
    }

    let context: EntryContext
    /// A model page to open on Discover, for the model page scene.
    var openModel: String?
    @State private var tab: Destination
    @State private var session = LivePrintSession()
    @State private var printerID = Samples.printers[0].id
    @State private var query = ""
    @State private var showsLive = false
    @Namespace private var zoom

    init(context: EntryContext, tab: Destination, openModel: String? = nil) {
        self.context = context
        self.openModel = openModel
        _tab = State(initialValue: tab)
    }

    private var livePrinter: Samples.Printer? { context.printers.first(where: \.isLiveSample) }

    var body: some View {
        TabView(selection: $tab) {
            Tab(value: Destination.discover) {
                DiscoverPage(context: context, openModel: openModel)
            } label: {
                Label(context.text("Discover"), systemImage: "safari")
            }
            Tab(value: Destination.create) {
                CreatePage(context: context)
            } label: {
                Label(context.text("Create"), systemImage: "plus.square.on.square")
            }
            Tab(value: Destination.library) {
                LibraryPage(context: context)
            } label: {
                Label(context.text("Library"), systemImage: "books.vertical")
            }
            Tab(value: Destination.printer) {
                PrinterDashboardPage(context: context, session: session, printerID: $printerID)
            } label: {
                Label(context.text("Printer"), systemImage: "printer")
            }
            Tab(value: Destination.search, role: .search) {
                SceneSearchPage(context: context, query: $query)
            }
        }
        .tabViewStyle(.sidebarAdaptable)
        .minimizesTabBarOnScroll()
        .statusAccessory(isEnabled: livePrinter != nil && tab != .printer && !session.isStopped) {
            Button { showsLive = true } label: {
                Color.clear.livePrint(session) { print in
                    PrintAccessory(context: context, printer: livePrinter ?? Samples.printers[0], print: print,
                                   haptics: tab != .printer)
                }
            }
            .buttonStyle(.plain)
            .zoomSource(id: "accessory", in: zoom)
            .accessibilityHint(Text(context.text("Opens the live camera.")))
            .accessibilityIdentifier(context.id("accessory"))
        }
        .fullScreenCover(isPresented: $showsLive) {
            GlassMediaLiveView(context: context, cameras: context.glassMediaCameras.filter { $0.printer == livePrinter?.name },
                               close: { showsLive = false })
                .zoomTransition(from: "accessory", in: zoom)
        }
    }
}

/// The print in the tab bar's accessory: the printer, its progress and time left, and a
/// finished check that wiggles once when the print is done.
private struct PrintAccessory: View {
    let context: EntryContext
    let printer: Samples.Printer
    let print: LivePrint
    /// Plays the finished haptic; off while the Printer tab, which plays its own, is showing.
    let haptics: Bool

    var body: some View {
        let percent = context.scenePercent(print.progress)
        AccessoryStatus(systemImage: print.isDone ? "checkmark.circle.fill" : print.isPaused ? "pause.circle.fill" : "printer.fill",
                        title: Text(context.text(printer.name)),
                        detail: Text(context.text(print.isDone ? "Finished"
                                                  : print.isPaused ? "Paused · \(percent)"
                                                  : "\(percent) · \(context.sceneDuration(minutes: print.minutesLeft))")),
                        inlineDetail: Text(print.isDone ? context.text("Finished") : percent),
                        progress: print.isDone ? nil : print.progress,
                        attention: AccessoryStatus.Attention(change: print.isDone ? 1 : 0, ongoing: !print.isDone && !print.isPaused))
            .contentTransition(.numericText(value: print.progress))
            .sensoryFeedback(.success, trigger: print.isDone) { _, done in done && haptics }
    }
}

/// The Create tab: the ways to make something, as rows that would each open their editor.
private struct CreatePage: View {
    let context: EntryContext

    private struct Editor: Hashable {
        let title: String
        let systemImage: String
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    row("New Plate", detail: "Arrange models and slice them", systemImage: "square.stack.3d.up.fill", color: .blue)
                    row("Capture an Object", detail: "Scan it with the camera", systemImage: "camera.viewfinder", color: .pink)
                    row("Make a Part", detail: "Hooks, boxes, brackets, from a few numbers", systemImage: "wand.and.sparkles",
                        color: .purple)
                }
            }
            .navigationDestination(for: Editor.self) { editor in
                ContentUnavailableView(context.text(editor.title), systemImage: editor.systemImage,
                                       description: Text(context.text("Its editor is a scene of its own in the Gallery.")))
                    .navigationTitle(context.text(editor.title))
            }
            .navigationTitle(context.text("Create"))
        }
    }

    private func row(_ title: String, detail: String, systemImage: String, color: Color) -> some View {
        NavigationLink(value: Editor(title: title, systemImage: systemImage)) {
            IconTileRow(Text(context.text(title)), subtitle: Text(context.text(detail)), systemImage: systemImage, color: color)
        }
    }
}

/// The Search tab: models and printers matching what's typed, or suggestions before anything is.
private struct SceneSearchPage: View {
    let context: EntryContext
    @Binding var query: String

    private var models: [Samples.Model] {
        let all = context.models + Samples.captures(context.conditions)
        guard !query.isEmpty else { return Array(all.prefix(4)) }
        return all.filter { context.text($0.name).localizedCaseInsensitiveContains(query) }
    }

    private var printers: [Samples.Printer] {
        guard !query.isEmpty else { return [] }
        return context.printers.filter { context.text($0.name).localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        NavigationStack {
            Group {
                if !query.isEmpty, models.isEmpty, printers.isEmpty {
                    ContentUnavailableView.search(text: query)
                } else {
                    List {
                        if !printers.isEmpty {
                            Section(context.text("Printers")) {
                                ForEach(printers) { printer in
                                    StatusRow(Text(context.text(printer.name)), detail: Text(context.text(printer.model)),
                                              state: printer.badgeState) {
                                        IdentityBadge(Samples.touch(for: printer), size: .small)
                                    }
                                }
                            }
                        }
                        Section(query.isEmpty ? context.text("Suggested") : context.text("Models")) {
                            ForEach(models) { model in
                                MediaRow(Text(context.text(model.name)), subtitle: Text(context.text(model.author)),
                                         chips: [RowChip(id: "material", title: Text(verbatim: model.material)),
                                                 RowChip(id: "license", title: Text(verbatim: model.license), systemImage: "c.circle")]) {
                                    CollectionArt.ModelThumbnail(model: model)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle(context.text("Search"))
            // On the page rather than the tab view, so the other tabs' bars don't carry a field.
            .searchable(text: $query, prompt: Text(context.text("Models, printers, prints")))
        }
    }
}
