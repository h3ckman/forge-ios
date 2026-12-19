// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// Thingforge's tabs, as the scenes show them: Discover, Create, Library and Printer in the
/// floating tab bar with Search in its own circle (D-33, rule 4), a sidebar on iPad. One live
/// print runs through all of it: the Printer tab shows it, and the other tabs carry it in the
/// tab bar's accessory, which zooms open into the live camera (rule 6). Each tab root has a
/// Settings button that opens Settings as a sheet (rules 4 and 8).
struct SceneShell: View {
    enum Destination: Hashable {
        case discover, create, library, printer, search
    }

    let context: EntryContext
    /// A model page to open on Discover, for the model page scene.
    var openModel: String?
    /// Opens Create's plate as it appears, for the plate editor scene.
    var opensPlate = false
    @State private var tab: Destination
    @State private var session = LivePrintSession()
    @State private var printerID = Samples.printers[0].id
    @State private var query = ""
    @State private var showsLive = false
    @State private var showsSettings = false
    @Namespace private var zoom

    init(context: EntryContext, tab: Destination, openModel: String? = nil, opensPlate: Bool = false) {
        self.context = context
        self.openModel = openModel
        self.opensPlate = opensPlate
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
                CreatePage(context: context, opensPlate: opensPlate)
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
                    .modifier(ShellSearchField(place: .page, text: $query, prompt: Text(context.text("Models, printers, prints"))))
            }
        }
        .tabViewStyle(.sidebarAdaptable)
        // The field: on the tab view at compact width, on the Search page at regular width.
        .modifier(ShellSearchField(place: .tabView, text: $query, prompt: Text(context.text("Models, printers, prints"))))
        .searchTabInOwnCircle()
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
        .sheet(isPresented: $showsSettings) {
            SettingsScene(context: context)
        }
        .environment(\.showSceneSettings, ShowSettingsAction { showsSettings = true })
    }
}

extension EnvironmentValues {
    /// Opens Thingforge's Settings from a tab root's toolbar (`settingsButton(_:isHidden:)`).
    @Entry var showSceneSettings = ShowSettingsAction {}
}

extension View {
    /// The Settings button every tab root carries at the leading end of its toolbar (rule 4);
    /// the shell opens Settings as a sheet (rule 8). Hidden while the page is selecting.
    func settingsButton(_ context: EntryContext, isHidden: Bool = false) -> some View {
        modifier(SettingsButton(context: context, isHidden: isHidden))
    }
}

private struct SettingsButton: ViewModifier {
    let context: EntryContext
    let isHidden: Bool
    @Environment(\.showSceneSettings) private var showSettings

    func body(content: Content) -> some View {
        content.toolbar {
            if !isHidden {
                ToolbarItem(placement: .topBarLeading) {
                    Button(context.text("Settings"), systemImage: "gearshape") { showSettings() }
                        .accessibilityIdentifier(context.id("settings"))
                }
            }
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

/// The Create tab: the ways to make something, and the plate in progress. Each row opens its
/// editor as a full-screen cover that zooms out of the row and closes with its X (rule 7).
private struct CreatePage: View {
    let context: EntryContext
    /// Opens the plate in progress as the page appears.
    let opensPlate: Bool
    @Environment(\.presentsOnAppear) private var presentsOnAppear
    @Environment(\.isGalleryThumbnail) private var isThumbnail
    @State private var editor: Editor?
    @State private var openedPlate = false
    /// Whether the open editor was tapped open, and so zooms out of its row.
    @State private var zoomsFromRow = false
    @Namespace private var zoom

    private enum Editor: String, Identifiable {
        case plate, capture, part, openPlate = "open-plate"
        var id: String { rawValue }
    }

    var body: some View {
        NavigationStack {
            // A cover can't open in a thumbnail, so the plate editor scene's card shows the editor in place.
            if opensPlate, isThumbnail { ScenePlateEditor(context: context) } else { page }
        }
        .fullScreenCover(item: $editor) { editor in
            if zoomsFromRow {
                cover(editor)
                    .zoomTransition(from: editor.id, in: zoom)
            } else {
                // Opened on its own as the scene appears, with no tap to grow from: a zoom out
                // of a row that's still sliding in stalls halfway and leaves the editor's bars
                // without touches, so it takes the cover's own transition.
                cover(editor)
            }
        }
        // Once only: the page appears again when its tab comes back or the cover closes.
        .onAppear {
            guard opensPlate, presentsOnAppear, !openedPlate else { return }
            openedPlate = true
            zoomsFromRow = false
            editor = .openPlate
        }
    }

    private var page: some View {
        List {
            Section {
                row(.plate, "New Plate", detail: "Arrange models and slice them", systemImage: "square.stack.3d.up.fill",
                    color: .blue)
                row(.capture, "Capture an Object", detail: "Scan it with the camera", systemImage: "camera.viewfinder",
                    color: .pink)
                row(.part, "Make a Part", detail: "Hooks, boxes, brackets, from a few numbers", systemImage: "wand.and.sparkles",
                    color: .purple)
            }
            Section(context.text("Plates")) {
                row(.openPlate, "Plate 1", detail: "Calibration cube and temperature tower",
                    systemImage: "square.on.square.dashed", color: .orange, identifier: "open-plate")
            }
        }
        .navigationTitle(context.text("Create"))
        .settingsButton(context)
    }

    @ViewBuilder private func cover(_ editor: Editor) -> some View {
        switch editor {
        case .plate, .openPlate: NavigationStack { ScenePlateEditor(context: context) }
        case .capture: CaptureScanScene(context: context)
        case .part: EditorPlaceholder(context: context, title: "Make a Part", systemImage: "wand.and.sparkles")
        }
    }

    /// A row in the label's colors rather than the tint: its title primary, its detail secondary.
    private func row(_ editor: Editor, _ title: String, detail: String, systemImage: String, color: Color,
                     identifier: String? = nil) -> some View {
        Button { zoomsFromRow = true; self.editor = editor } label: {
            IconTileRow(Text(context.text(title)), subtitle: Text(context.text(detail)), systemImage: systemImage, color: color)
        }
        .tint(.primary)
        .zoomSource(id: editor.id, in: zoom)
        .accessibilityIdentifier(context.id(identifier ?? "create.\(editor.id)"))
    }
}

/// An editor the scenes don't build yet, in its cover with its X.
private struct EditorPlaceholder: View {
    let context: EntryContext
    let title: String
    let systemImage: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ContentUnavailableView(context.text(title), systemImage: systemImage,
                                   description: Text(context.text("The part maker isn't a scene in the Gallery yet.")))
                .navigationTitle(context.text(title))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(role: .close) { dismiss() }
                    }
                }
        }
    }
}

/// The Search tab: models and printers matching what's typed, or suggestions before anything is.
/// At regular width its field is on this page (`SearchFieldPlace`).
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
            .settingsButton(context)
        }
    }
}
