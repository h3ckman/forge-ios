// SPDX-License-Identifier: AGPL-3.0-only
import Diagnostics
import SwiftUI
import ForgeUI
import ModelViewer
import TipKit

/// How the Workspace's three regions sit in a window of a given size (forge docs/ui-design.md,
/// "Layout classes"). Decided from the window's size, never the device.
enum WorkspaceArrangement: Equatable {
    /// Compact: the canvas full screen, the inspector in a bottom sheet (objects inside it).
    case sheet
    /// Compact height (a phone in landscape): the canvas, with the inspector as a side panel.
    case sidePanel
    /// Medium and wider: navigator, canvas, inspector. `navigatorShown` is the starting state
    /// of the collapsible navigator: hidden at medium, shown at expanded and large.
    case split(navigatorShown: Bool)

    init(size: CGSize) {
        if WorkspaceLayout.isCompactHeight(size.height) && size.width > size.height {
            self = .sidePanel
            return
        }
        switch WorkspaceLayout(width: size.width) {
        case .compact: self = .sheet
        case .medium: self = .split(navigatorShown: false)
        case .expanded, .large: self = .split(navigatorShown: true)
        }
    }
}

/// The Workspace in Prepare mode: arrange and edit the plate, then Slice.
struct WorkspaceView: View {
    @Bindable var model: WorkspaceModel
    /// Snapshot tests draw a placeholder instead of RealityKit, which doesn't render offscreen.
    var drawsCanvas = true
    @State private var size: CGSize = .zero
    @State private var columns: NavigationSplitViewVisibility = .all
    @State private var inspectorShown = true
    @State private var sidePanelShown = true
    @State private var detent: PresentationDetent = .height(Self.sheetHeight)
    /// Where the canvas starts below the bar in the side-panel layout, to start the panel there.
    @State private var canvasTop: CGFloat = 0
    /// *Keep this plate?* is showing (closing with unsaved changes; tests set it to draw it).
    @State var askingToKeep = false
    @State private var keepError: String?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openHelp) private var openHelp
    private let gesturesTip = WorkspaceGesturesTip()

    /// The inspector sheet's smallest detent on a phone: the Slice button (full width, so the
    /// large size), then the Print settings header and its first row, so nothing is cut through.
    static let sheetHeight: CGFloat = 254

    private var arrangement: WorkspaceArrangement { WorkspaceArrangement(size: size) }

    var body: some View {
        Group {
            // Nothing until the window is measured, so a phone layout (and its sheet) never
            // flashes up in an iPad window.
            if size == .zero { Color(white: 0.12).ignoresSafeArea() } else { content }
        }
            .helpSheet()
            .onAppear { WorkspaceGesturesTip.opened.sendDonation() }
            .onChange(of: model.mode, initial: true) { _, mode in ProblemReports.shared.showing(ReportContextTags.screen(mode)) }
            .onChange(of: model.slicedRevision) { _, revision in
                if revision != nil { FirstSliceTip.sliced.sendDonation() }
            }
            // A tip ends once the person has done what it explains.
            .onChange(of: model.editor.cameraIsHome) { _, home in
                if !home { gesturesTip.invalidate(reason: .actionPerformed) }
            }
            .onChange(of: model.editor.selection) { _, selection in
                if selection != nil { gesturesTip.invalidate(reason: .actionPerformed) }
            }
            .onChange(of: model.mode) { _, mode in
                if mode == .preview { FirstSliceTip().invalidate(reason: .actionPerformed) }
            }
            .onChange(of: model.inspectorPath) { _, path in
                if path.contains(.handOff) { FirstSliceTip().invalidate(reason: .actionPerformed) }
            }
            .onGeometryChange(for: CGSize.self) { $0.size } action: { newSize in
                // Decide the columns in the same update that first builds the split view, so it
                // starts with the navigator shown or hidden rather than changing afterwards.
                let new = WorkspaceArrangement(size: newSize)
                if size == .zero || new != arrangement {
                    if case .split(let shown) = new { columns = shown ? .all : .detailOnly }
                    // The sheet covers the bottom of the canvas on a phone; keep the plate above it.
                    model.editor.obscuredBottom = new == .sheet ? Self.sheetHeight + 34 : 0
                }
                size = newSize
            }
            .focusedSceneValue(\.workspace, model)
            .task { await model.loadProfiles() }
            .task(id: model.selection) { await model.loadProcessValues() }
            .onChange(of: model.hasGCode) { _, has in if !has { model.mode = .prepare } }
    }

    @ViewBuilder private var content: some View {
        switch arrangement {
        case .sheet:
            NavigationStack {
                canvas
                    .ignoresSafeArea(edges: .bottom)
                    .toolbar { toolbar(compact: true) }
                    .navigationBarTitleDisplayMode(.inline)
            }
            .sheet(isPresented: Binding(get: { arrangement == .sheet }, set: { _ in })) {
                WorkspaceInspector(model: model, showsObjects: true, hidesRootBar: true)
                    .presentationDetents([.height(Self.sheetHeight), .medium, .large], selection: $detent)
                    .presentationBackgroundInteraction(.enabled(upThrough: .medium))
                    .interactiveDismissDisabled()
                    .workspaceSheets(model)
                    .modifier(keepPrompt)
                    .onChange(of: model.inspectorPath) { _, path in growSheet(for: path.last) }
            }
        case .sidePanel:
            NavigationStack {
                canvas
                    .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.top } action: { canvasTop = $0 }
                    .ignoresSafeArea(edges: .bottom)
                    .toolbar {
                        toolbar(compact: true)
                        ToolbarItem(placement: .topBarTrailing) {
                            Button(sidePanelShown ? "Hide Inspector" : "Show Inspector", systemImage: "sidebar.trailing") {
                                withAnimation(reduceMotion ? nil : .snappy) { sidePanelShown.toggle() }
                            }
                        }
                    }
                    .navigationBarTitleDisplayMode(.inline)
            }
            // Over the canvas's navigation stack rather than inside it, so the panel's own stack
            // (its pages) stays separate and its hidden bar doesn't hide the canvas's toolbar.
            .overlay(alignment: .topTrailing) {
                if sidePanelShown {
                    WorkspaceInspector(model: model, showsObjects: true, hidesRootBar: true)
                        .frame(width: Tokens.Size.inspectorWidth)
                        .clipShape(.rect(cornerRadius: Tokens.Radius.xl))
                        .padding(Tokens.Spacing.s)
                        .padding(.top, canvasTop)
                        .ignoresSafeArea(edges: .top)
                        .transition(.move(edge: .trailing))
                }
            }
            .workspaceSheets(model)
            .modifier(keepPrompt)
        case .split:
            NavigationSplitView(columnVisibility: $columns) {
                ObjectList(model: model)
                    .navigationTitle(model.title)
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) { closeButton }
                    }
            } detail: {
                canvas
                    .toolbar { toolbar(compact: false) }
                    .navigationBarTitleDisplayMode(.inline)
            }
            // On the split view rather than the canvas: a full-height column whose navigation
            // stack is its own, not folded into the detail column's.
            .inspector(isPresented: $inspectorShown) {
                WorkspaceInspector(model: model, showsObjects: false) { inspectorShown = false }
                    .inspectorColumnWidth(min: 280, ideal: 320, max: 400)
            }
            .workspaceSheets(model)
            .modifier(keepPrompt)
        }
    }

    /// A page pushed in the phone's sheet needs more than the smallest detent: an object's
    /// numbers fit at medium, with the plate still in view; lists and Print want the height.
    private func growSheet(for page: WorkspaceModel.InspectorPage?) {
        guard let page else { return }
        let wanted: PresentationDetent = if case .object = page { .medium } else { .large }
        if detent == .height(Self.sheetHeight) || (wanted == .large && detent == .medium) { detent = wanted }
    }

    // MARK: Canvas

    @ViewBuilder private var canvas: some View {
        if model.mode == .preview {
            // On a phone the sliders stay above the inspector sheet's smallest detent.
            PreviewPane(model: model, drawsCanvas: drawsCanvas)
                .padding(.bottom, arrangement == .sheet ? Self.sheetHeight + 34 : 0)
                .background(PreviewPane.canvasBackground.ignoresSafeArea())
        } else {
            plateCanvas
        }
    }

    @ViewBuilder private var plateCanvas: some View {
        ZStack {
            if drawsCanvas {
                PlateCanvas(editor: model.editor)
            } else {
                CanvasPlaceholder()
            }
            if model.editor.plate.objects.isEmpty {
                if model.isImporting {
                    ProgressView("Opening model…")
                        .padding(.bottom, arrangement == .sheet ? Self.sheetHeight : 0)
                } else {
                    emptyPlate
                }
            }
        }
        .overlay(alignment: .top) {
            if !model.editor.plate.objects.isEmpty {
                TipView(gesturesTip) { _ in
                    gesturesTip.invalidate(reason: .actionPerformed)
                    openHelp(.workspace)
                }
                    .frame(maxWidth: 420)
                    .padding(.horizontal, Tokens.Spacing.l)
                    .padding(.top, Tokens.Spacing.s)
            }
        }
        .overlay(alignment: .bottom) {
            PlateCanvasControls(editor: model.editor) { model.editor.goHome(animated: !reduceMotion) }
                .padding(.bottom, arrangement == .sheet ? Self.sheetHeight + 50 : Tokens.Spacing.l)
        }
        .overlay(alignment: .bottomLeading) {
            ResetViewButton { model.editor.goHome(animated: !reduceMotion) }
                .padding(.leading, Tokens.Spacing.l)
                .padding(.bottom, arrangement == .sheet ? Self.sheetHeight + 50 : Tokens.Spacing.l)
        }
        .dropDestination(for: URL.self) { urls, _ in
            Task { await model.importFiles(urls) }
            return !urls.isEmpty
        }
        .alert("Some files couldn't be opened", isPresented: Binding(
            get: { model.importError != nil }, set: { if !$0 { model.importError = nil } })) {
            Button("OK") { model.importError = nil }
        } message: {
            Text(model.importError ?? "")
        }
    }

    private var emptyPlate: some View {
        ContentUnavailableView {
            Label("Nothing on the plate", systemImage: "cube.transparent")
        } description: {
            Text("Add an STL, 3MF, or OBJ from Files, or drop one here.")
        } actions: {
            Button("Add Model…") { model.showingImporter = true }
                .actionButton(.primary)
            Button("Add a Test Cube") { model.addTestCube() }
        }
        // On a panel, so the bed's lines don't run through the text.
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: 360)
        .background(.regularMaterial, in: .rect(cornerRadius: Tokens.Radius.xl))
        .padding(Tokens.Spacing.l)
        .padding(.bottom, arrangement == .sheet ? Self.sheetHeight : 0)
    }

    // MARK: Toolbar

    private var closeButton: some View {
        Button("Close", systemImage: "xmark") { close() }
            .keyboardShortcut("w", modifiers: .command)
    }

    // MARK: Closing

    /// Closes the plate, first asking *Keep this plate?* when it has unsaved changes (a plate
    /// unchanged, or sliced into its project, closes straight away).
    private func close() {
        if model.hasUnsavedChanges { askingToKeep = true } else { dismiss() }
    }

    private var keepPrompt: KeepPlatePrompt {
        KeepPlatePrompt(isPresented: $askingToKeep, objectCount: model.editor.plate.objects.count, error: $keepError,
                        keep: {
                            Task {
                                do {
                                    try await KeptPlates.shared.keep(model)
                                    dismiss()
                                } catch {
                                    keepError = error.localizedDescription
                                }
                            }
                        },
                        discard: { dismiss() })
    }

    @ToolbarContentBuilder
    private func toolbar(compact: Bool) -> some ToolbarContent {
        // On a phone, and on an iPad while the navigator (which has its own) is collapsed.
        if compact || columns == .detailOnly {
            ToolbarItem(placement: .topBarLeading) { closeButton }
        }
        ToolbarItem(placement: .principal) {
            // Until there's G-code there's nothing to preview, so the bar shows the plate's
            // name rather than a switch with one usable side.
            if model.hasGCode {
                Picker("Mode", selection: $model.mode) {
                    Text("Prepare").tag(WorkspaceModel.Mode.prepare)
                    Text("Preview").tag(WorkspaceModel.Mode.preview)
                }
                .pickerStyle(.segmented)
                .fixedSize()
            } else {
                Text(model.title).font(.headline).lineLimit(1)
            }
        }
        ToolbarItemGroup(placement: .topBarTrailing) {
            Button("Undo", systemImage: "arrow.uturn.backward") { model.editor.undo() }
                .disabled(!model.editor.canUndo)
            if compact {
                // A phone's bar has room for the mode switch, Undo and one more button.
                Menu("More", systemImage: "ellipsis") { plateActions }
            } else {
                plateActions
            }
            if !compact {
                Button("Slice", systemImage: "square.stack.3d.up") { model.startSlice() }
                    .disabled(!model.canSlice)
                    .actionButton(.primary)
                if !inspectorShown {
                    Button("Show Inspector", systemImage: "sidebar.trailing") { inspectorShown = true }
                }
            }
        }
    }
}

extension WorkspaceView {
    @ViewBuilder fileprivate var plateActions: some View {
        Button("Redo", systemImage: "arrow.uturn.forward") { model.editor.redo() }
            .disabled(!model.editor.canRedo)
        Button("Add Model", systemImage: "plus") { model.showingImporter = true }
        Button("View in AR", systemImage: "arkit") { model.showAR() }
            .disabled(model.editor.plate.objects.isEmpty || model.isPreparingAR)
            .accessibilityHint("Shows the selected model, or the whole plate, life size through the camera.")
    }
}

/// Where RealityKit would draw, in snapshot tests: the bed's color and an outline.
struct CanvasPlaceholder: View {
    var body: some View {
        Color(white: 0.12)
            .overlay {
                RoundedRectangle(cornerRadius: 6)
                    .stroke(Color(white: 0.4), lineWidth: 1)
                    .aspectRatio(1, contentMode: .fit)
                    .padding(60)
            }
            .accessibilityHidden(true)
    }
}

private extension View {
    /// The Files picker for models and View in AR, attached to whichever view is on top (the
    /// inspector sheet, when there is one).
    func workspaceSheets(_ model: WorkspaceModel) -> some View {
        arQuickLook(Binding(get: { model.arFile }, set: { model.arFile = $0 }))
        .alert("This model couldn't be shown in AR", isPresented: Binding(
            get: { model.arError != nil }, set: { if !$0 { model.arError = nil } })) {
            Button("OK") { model.arError = nil }
        } message: {
            Text(model.arError ?? "")
        }
        .fileImporter(isPresented: Binding(get: { model.showingImporter }, set: { model.showingImporter = $0 }),
                     allowedContentTypes: WorkspaceModel.importTypes, allowsMultipleSelection: true) { result in
            if case .success(let urls) = result { Task { await model.importFiles(urls) } }
        }
    }
}

// MARK: Menu-bar commands (iPad) and keyboard shortcuts

extension FocusedValues {
    @Entry var workspace: WorkspaceModel?
}

struct WorkspaceCommands: Commands {
    @FocusedValue(\.workspace) private var workspace

    var body: some Commands {
        CommandGroup(replacing: .undoRedo) {
            Button("Undo") { workspace?.editor.undo() }
                .keyboardShortcut("z", modifiers: .command)
                .disabled(workspace?.editor.canUndo != true)
            Button("Redo") { workspace?.editor.redo() }
                .keyboardShortcut("z", modifiers: [.command, .shift])
                .disabled(workspace?.editor.canRedo != true)
        }
        CommandMenu("Plate") {
            Button("Add Model…") { workspace?.showingImporter = true }
                .keyboardShortcut("o", modifiers: .command)
            Button("Add a Test Cube") { workspace?.addTestCube() }
            Divider()
            Button("Slice") { workspace?.startSlice() }
                .keyboardShortcut("r", modifiers: .command)
                .disabled(workspace?.canSlice != true)
            Divider()
            Button("Arrange") { workspace?.editor.arrange() }
                .keyboardShortcut("a", modifiers: [.command, .shift])
                .disabled(workspace?.editor.plate.objects.isEmpty != false)
            Button("Lay Flat") { if let w = workspace, let id = w.editor.selection { w.editor.autoLayFlat(id) } }
                .disabled(workspace?.editor.selection == nil)
            Button("Center on Bed") { if let w = workspace, let id = w.editor.selection { w.editor.center(id) } }
                .disabled(workspace?.editor.selection == nil)
            Button("Duplicate") { if let w = workspace, let id = w.editor.selection { w.editor.duplicate(id) } }
                .keyboardShortcut("d", modifiers: .command)
                .disabled(workspace?.editor.selection == nil)
        }
        CommandGroup(after: .toolbar) {
            Button("Reset View") { workspace?.editor.goHome() }
                .keyboardShortcut("0", modifiers: .command)
            Button("Zoom In") { workspace?.editor.zoom(by: OrbitCamera.zoomStep) }
                .keyboardShortcut("+", modifiers: .command)
            Button("Zoom Out") { workspace?.editor.zoom(by: 1 / OrbitCamera.zoomStep) }
                .keyboardShortcut("-", modifiers: .command)
        }
    }
}

/// How to move around the plate, over the canvas once a part is on it. Turning, zooming or
/// selecting ends it.
struct WorkspaceGesturesTip: Tip {
    static let opened = Tips.Event(id: "workspace.opened")

    var id: String { "workspace.gestures" }
    var title: Text { Text("Move around the plate") }
    var message: Text? { Text("Drag to turn, pinch to zoom, two fingers to pan. Tap a part, then drag to move it.") }
    var image: Image? { Image(systemName: "hand.draw") }
    var actions: [Action] { [Action(id: "learnMore", title: String(localized: "Learn more"))] }
    var rules: [Rule] {
        [#Rule(TipsSetting.$showsTips) { $0 }, #Rule(Self.opened) { $0.donations.count >= 1 }]
    }
    var options: [any TipOption] { [MaxDisplayCount(1)] }
}
