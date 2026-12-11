// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import ForgeUI
import ModelViewer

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
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.appGuides) private var guides

    /// The inspector sheet's smallest detent on a phone: the Slice button and a line of status.
    static let sheetHeight: CGFloat = 150

    private var arrangement: WorkspaceArrangement { WorkspaceArrangement(size: size) }

    var body: some View {
        Group {
            // Nothing until the window is measured, so a phone layout (and its sheet) never
            // flashes up in an iPad window.
            if size == .zero { Color(white: 0.12).ignoresSafeArea() } else { content }
        }
            .onAppear { guides?.donate("workspace.opened") }
            .onChange(of: model.slicedRevision) { _, revision in
                if revision != nil { guides?.donate("slice.finished") }
            }
            // A tip ends once the person has done what it explains.
            .onChange(of: model.editor.cameraIsHome) { _, home in
                if !home { guides?.acted(on: "workspace.gestures") }
            }
            .onChange(of: model.editor.selection) { _, selection in
                if selection != nil { guides?.acted(on: "workspace.gestures") }
            }
            .onChange(of: model.mode) { _, mode in
                if mode == .preview { guides?.acted(on: "workspace.firstSlice") }
            }
            .onChange(of: model.showingHandOff) { _, showing in
                if showing { guides?.acted(on: "workspace.firstSlice") }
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
                NavigationStack {
                    PrepareInspector(model: model, showsObjects: true)
                        .toolbar(.hidden, for: .navigationBar)
                }
                .presentationDetents([.height(Self.sheetHeight), .medium, .large])
                .presentationBackgroundInteraction(.enabled(upThrough: .medium))
                .interactiveDismissDisabled()
                .workspaceSheets(model)
            }
        case .sidePanel:
            NavigationStack {
                canvas
                    .overlay(alignment: .trailing) {
                        if sidePanelShown {
                            PrepareInspector(model: model, showsObjects: true)
                                .frame(width: Tokens.Size.inspectorWidth)
                                .clipShape(.rect(cornerRadius: Tokens.Radius.xl))
                                .padding(Tokens.Spacing.s)
                                .transition(.move(edge: .trailing))
                        }
                    }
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
            .workspaceSheets(model)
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
                    .inspector(isPresented: $inspectorShown) {
                        PrepareInspector(model: model, showsObjects: false)
                            .inspectorColumnWidth(min: 280, ideal: 320, max: 400)
                            .toolbar {
                                Button("Hide Inspector", systemImage: "sidebar.trailing") { inspectorShown.toggle() }
                            }
                    }
            }
            .workspaceSheets(model)
        }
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
                GuideTipView("workspace.gestures")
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
                .buttonStyle(.borderedProminent)
            Button("Add a Test Cube") { model.addTestCube() }
        }
        .padding(.bottom, arrangement == .sheet ? Self.sheetHeight : 0)
    }

    // MARK: Toolbar

    private var closeButton: some View {
        Button("Close", systemImage: "xmark") { dismiss() }
            .keyboardShortcut("w", modifiers: .command)
    }

    @ToolbarContentBuilder
    private func toolbar(compact: Bool) -> some ToolbarContent {
        // On a phone, and on an iPad while the navigator (which has its own) is collapsed.
        if compact || columns == .detailOnly {
            ToolbarItem(placement: .topBarLeading) { closeButton }
        }
        ToolbarItem(placement: .principal) {
            Picker("Mode", selection: $model.mode) {
                Text("Prepare").tag(WorkspaceModel.Mode.prepare)
                Text("Preview").tag(WorkspaceModel.Mode.preview)
            }
            .pickerStyle(.segmented)
            .frame(maxWidth: 220)
            .disabled(!model.hasGCode)
            .accessibilityHint(model.hasGCode ? "" : "Slice the plate to preview it.")
        }
        ToolbarItemGroup(placement: .topBarTrailing) {
            Button("Undo", systemImage: "arrow.uturn.backward") { model.editor.undo() }
                .disabled(!model.editor.canUndo)
            Button("Redo", systemImage: "arrow.uturn.forward") { model.editor.redo() }
                .disabled(!model.editor.canRedo)
            Button("Add Model", systemImage: "plus") { model.showingImporter = true }
            Button("View in AR", systemImage: "arkit") { model.showAR() }
                .disabled(model.editor.plate.objects.isEmpty)
                .accessibilityHint("Shows the selected model, or the whole plate, life size through the camera.")
            if !compact {
                Button("Slice", systemImage: "square.stack.3d.up") { model.startSlice() }
                    .disabled(!model.canSlice)
                    .buttonStyle(.borderedProminent)
                if !inspectorShown {
                    Button("Show Inspector", systemImage: "sidebar.trailing") { inspectorShown = true }
                }
            }
        }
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
    /// The Files picker for models and the Print / Export sheet, attached to whichever view
    /// is on top (the inspector sheet, when there is one).
    func workspaceSheets(_ model: WorkspaceModel) -> some View {
        sheet(isPresented: Binding(get: { model.showingHandOff }, set: { model.showingHandOff = $0 })) {
            NavigationStack { SliceHandOffSheet(model: model) }
        }
        .fullScreenCover(item: Binding(get: { model.arContent }, set: { model.arContent = $0 })) { content in
            ModelARView(mesh: content.mesh, name: content.name)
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
