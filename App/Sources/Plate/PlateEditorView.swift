// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import ModelViewer
import PrinterKit
import SwiftUI
import TipKit

/// The plate: a full-screen cover zooming from what opened it (UI-7, SWIFTUI-59), the real canvas
/// full bleed and dark, glass controls floating over it, Undo, Redo and the slice button in the
/// bottom bar, and the inspector. Three arrangements by the window's size (`WorkspaceArrangement`):
/// on a phone the inspector is a sheet; on its side, a panel over the canvas; medium and wider, the
/// object list, the canvas and an inspector column. Every arrangement reads the one `WorkspaceModel`,
/// so changing it keeps the selection, the camera, the edits and the slice.
struct PlateEditorView: View {
    let session: WorkspaceSession
    /// Where Save Plate keeps the plate.
    let keptPlates: KeptPlates
    /// Library's save location, where From Library… opens Files.
    let libraryFolder: URL?
    /// Previews and snapshot tests draw a placeholder instead of the 3D canvas.
    var drawsCanvas = true
    @Bindable private var model: WorkspaceModel
    @State private var handOff: PlateHandOff
    @State private var size: CGSize = .zero
    @State private var columns: NavigationSplitViewVisibility = .all
    @State private var inspectorShown: Bool
    @State private var sidePanelShown = true
    @State private var detent: PresentationDetent = .height(Self.sheetHeight)
    /// How much of the canvas the phone's inspector sheet covers.
    @State private var sheetCover: CGFloat = 0
    @State private var dock = HorizontalEdge.leading
    /// Where the side panel starts, below the bar.
    @State private var canvasTop: CGFloat = 0
    /// The Files picker opens at Library's folder (From Library…).
    @State private var importingFromLibrary = false
    @State private var askingToSave = false
    @State private var saveError: String?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openHelp) private var openHelp
    @Environment(\.plateZoom) private var plateZoom
    @Environment(ProblemReports.self) private var problems
    /// The Printer tab's connection; a preview has none.
    @Environment(PrinterStore.self) private var livePrinter: PrinterStore?
    private let gesturesTip = WorkspaceGesturesTip()

    /// The inspector sheet's smallest detent on a phone: the Print Settings header and its first rows.
    static let sheetHeight: CGFloat = 254

    /// - Parameters:
    ///   - inspectorShown: whether a phone's inspector sheet is up when the plate opens; the wider
    ///     arrangements always start with their inspector column.
    ///   - handOff: the plate's Print flow, its own by default; a test passes one whose store is
    ///     already connected to the plate's printer, which `connect(to:)` then leaves in place.
    init(session: WorkspaceSession, keptPlates: KeptPlates, libraryFolder: URL?, drawsCanvas: Bool = true, inspectorShown: Bool = false,
         handOff: PlateHandOff? = nil) {
        self.session = session
        self.keptPlates = keptPlates
        self.libraryFolder = libraryFolder
        self.drawsCanvas = drawsCanvas
        model = session.model
        _handOff = State(initialValue: handOff ?? PlateHandOff(model: session.model))
        _inspectorShown = State(initialValue: inspectorShown)
    }

    private var arrangement: WorkspaceArrangement { WorkspaceArrangement(size: size) }
    /// The phone's inspector sheet is up, so prompts and pickers present from it.
    private var sheetIsUp: Bool { arrangement == .sheet && inspectorShown }
    /// The inspector is on screen, in whichever form this window gives it.
    private var inspectorIsShown: Bool { arrangement == .sidePanel ? sidePanelShown : inspectorShown }

    var body: some View {
        if let source = session.zoomSource, let plateZoom {
            editor.zoomTransition(from: source, in: plateZoom)
        } else {
            editor
        }
    }

    private var editor: some View {
        Group {
            // Nothing until the window is measured, so a phone layout (and its sheet) never
            // flashes up in an iPad window.
            if size == .zero { ForgeGCodePalette.canvasBackground.ignoresSafeArea() } else { content }
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { newSize in
            // Decide the columns in the same update that first builds the split view, so it
            // starts with the navigator shown or hidden rather than changing afterwards.
            let new = WorkspaceArrangement(size: newSize)
            if size == .zero || new != arrangement {
                if case .split(let shown) = new {
                    columns = shown ? .all : .detailOnly
                    inspectorShown = true
                }
            }
            // Turning the phone brings the running start along.
            if new != arrangement, handOff.start.isStarting {
                inspectorShown = true
                sidePanelShown = true
            }
            size = newSize
        }
        .onChange(of: sheetIsUp ? sheetCover : 0, initial: true) { _, covered in
            // The plate's home view stays above the phone's inspector sheet, up to its middle detent.
            model.editor.obscuredBottom = min(covered, size.height / 2)
        }
        .interactiveDismissDisabled(handOff.start.isStarting)
        .helpSheet()
        .onAppear { WorkspaceGesturesTip.opened.sendDonation() }
        .onChange(of: model.mode, initial: true) { _, mode in problems.showing(ReportContextTags.screen(mode)) }
        .onChange(of: model.isSlicing) { _, slicing in
            if slicing { problems.slicing(with: model.slicer, of: model.slicers) }
        }
        .onChange(of: model.profilesState == .loading ? nil : model.unreadableSlicers, initial: true) { _, unreadable in
            if let unreadable { problems.read(model.slicers, without: unreadable) }
        }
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
        .onChange(of: model.hasGCode) { _, has in if !has { model.mode = .prepare } }
        .focusedSceneValue(\.workspace, model)
        .task { await model.loadProfiles() }
        .task(id: model.processSource) { await model.loadProcessValues() }
        .task(id: handOff.need(inspectorIsShown: inspectorIsShown)) {
            await handOff.follow(handOff.need(inspectorIsShown: inspectorIsShown))
        }
        .onDisappear { Task { await handOff.hangUp() } }
    }

    @ViewBuilder private var content: some View {
        switch arrangement {
        case .sheet:
            NavigationStack {
                stage
            }
            // Outside the canvas's stack, so the sheet's hidden first bar stays the sheet's own.
            .inspector(isPresented: $inspectorShown) {
                inspector(showsObjects: true, hidesRootBar: true)
                    .presentationDetents([.height(Self.sheetHeight), .medium, .large], selection: $detent)
                    .presentationBackgroundInteraction(.enabled(upThrough: .medium))
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { sheetCover = $0 }
                    .onChange(of: model.inspectorPath) { _, path in growSheet(for: path.last) }
                    .plateSheets(model, isActive: sheetIsUp, libraryFolder: importingFromLibrary ? libraryFolder : nil)
                    .modifier(closePrompt(isActive: sheetIsUp))
                    .modifier(memoryPrompt(isActive: sheetIsUp))
            }
            .plateSheets(model, isActive: !sheetIsUp, libraryFolder: importingFromLibrary ? libraryFolder : nil)
            .modifier(closePrompt(isActive: !sheetIsUp))
            .modifier(memoryPrompt(isActive: !sheetIsUp))
        case .sidePanel:
            NavigationStack {
                stage
                    .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.top } action: { canvasTop = $0 }
            }
            // Over the canvas's stack rather than inside it, so the panel's own stack keeps its
            // pages and its hidden bar doesn't hide the canvas's toolbar.
            .overlay(alignment: .topTrailing) {
                if sidePanelShown {
                    inspector(showsObjects: true, hidesRootBar: true)
                        .frame(width: Tokens.Size.inspectorWidth)
                        .clipShape(.rect(cornerRadius: Tokens.Radius.xl))
                        .padding(Tokens.Spacing.s)
                        .padding(.top, canvasTop)
                        .ignoresSafeArea(edges: .top)
                        .transition(.move(edge: .trailing))
                }
            }
            .plateSheets(model, isActive: true, libraryFolder: importingFromLibrary ? libraryFolder : nil)
            .modifier(closePrompt(isActive: true))
            .modifier(memoryPrompt(isActive: true))
        case .split:
            NavigationSplitView(columnVisibility: $columns) {
                PlateObjectListView(model: model) { importModel(fromLibrary: false) }
                    .navigationTitle(model.title)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button(role: .close) { close() }
                                .keyboardShortcut("w", modifiers: .command)
                                .disabled(handOff.start.isStarting)
                        }
                    }
            } detail: {
                stage
            }
            // The list sits beside the canvas, never over its floating controls.
            .navigationSplitViewStyle(.balanced)
            // On the split view rather than the canvas: a full-height column whose stack is its own.
            .inspector(isPresented: $inspectorShown) {
                inspector(showsObjects: false, hidesRootBar: false)
                    .inspectorColumnWidth(min: 280, ideal: 320, max: 400)
            }
            .plateSheets(model, isActive: true, libraryFolder: importingFromLibrary ? libraryFolder : nil)
            .modifier(closePrompt(isActive: true))
            .modifier(memoryPrompt(isActive: true))
        }
    }

    private func inspector(showsObjects: Bool, hidesRootBar: Bool) -> some View {
        PlateInspectorView(model: model, handOff: handOff, showsObjects: showsObjects, hidesRootBar: hidesRootBar) { importModel(fromLibrary: false) }
    }

    /// The canvas or Preview, with the plate's bars.
    private var stage: some View {
        Group {
            if model.mode == .preview {
                PlatePreviewView(model: model, drawsCanvas: drawsCanvas)
            } else {
                canvas
            }
        }
        .navigationTitle(model.title)
        .navigationSubtitle(subtitle)
        .navigationBarTitleDisplayMode(.inline)
        // The canvas is always dark, so the bars' words and glass are too.
        .toolbarColorScheme(.dark, for: .navigationBar, .bottomBar)
        .toolbar {
            PlateToolbar(model: model, showsClose: arrangement != .split(navigatorShown: true) || columns == .detailOnly,
                         isStartingPrint: handOff.start.isStarting, close: close, toggleInspector: toggleInspector,
                         open: open, help: { openHelp(.plate) })
        }
    }

    // MARK: Canvas

    private var canvas: some View {
        ZStack {
            // Only the canvas runs under the bars and the sidebar; the controls over it keep to
            // the safe area.
            Group {
                if drawsCanvas {
                    PlateCanvas(editor: model.editor)
                        .accessibilityIdentifier("plate.canvas")
                } else {
                    CanvasPlaceholder()
                }
            }
            .ignoresSafeArea()
            if model.editor.plate.objects.isEmpty {
                PlateEmptyStateView(model: model) { importModel(fromLibrary: false) }
                    .padding(.bottom, bottomCover)
            }
        }
        .overlay(alignment: .top) { topNotes }
        .overlay(alignment: model.editor.isPickingFace ? .bottom : dock == .leading ? .leading : .trailing) {
            if model.editor.selection != nil || model.editor.isPickingFace {
                PlateToolPaletteView(editor: model.editor, dock: $dock)
                    .padding(Tokens.Spacing.m)
                    // Centered in what's left between the bar and the Add button (and the sheet).
                    .padding(.bottom, model.editor.isPickingFace ? bottomCover : bottomCover + Tokens.Size.hitTarget + Tokens.Spacing.m)
            }
        }
        .overlay(alignment: dock == .leading ? .topTrailing : .topLeading) {
            PlateViewControlsView(editor: model.editor)
                .padding(Tokens.Spacing.m)
        }
        .overlay(alignment: .bottomLeading) {
            if !model.editor.isPickingFace {
                PlateAddMenuView(model: model, importModel: importModel(fromLibrary:))
                    .padding(Tokens.Spacing.m)
                    .padding(.bottom, bottomCover)
            }
        }
        .paced(.forge(duration: Tokens.Motion.Duration.slow), value: dock)
        .dropDestination(for: URL.self) { urls, _ in
            Task { await model.importFiles(urls) }
            return !urls.isEmpty
        }
    }

    /// What the phone's inspector sheet covers of the canvas's bottom, so the floating controls stay above it.
    private var bottomCover: CGFloat { sheetIsUp ? min(sheetCover, size.height / 2) : 0 }

    /// The open question or what doesn't fit, and the gestures tip, at the canvas's top.
    private var topNotes: some View {
        VStack(spacing: Tokens.Spacing.s) {
            if let question = model.question {
                CaptureBadge(Text(question), systemImage: "questionmark.circle.fill", tone: .caution)
                    .accessibilityIdentifier("plate.question")
            } else if let warning = Self.fitWarning(for: model) {
                CaptureBadge(Text(warning), systemImage: "exclamationmark.triangle.fill", tone: .caution)
                    .accessibilityIdentifier("plate.fit-warning")
            }
            if model.question == nil, let printer = model.printer, let volume = model.smallerVolume(reported: reportedVolume) {
                CaptureBadge(Text(Self.smallerWords(printer: printer.name, volume)), systemImage: "exclamationmark.triangle.fill", tone: .caution)
                    .accessibilityIdentifier("plate.smaller-printer")
            }
            if !model.editor.plate.objects.isEmpty {
                TipView(gesturesTip) { _ in
                    gesturesTip.invalidate(reason: .actionPerformed)
                    openHelp(.plate)
                }
                .frame(maxWidth: 420)
                .padding(.horizontal, Tokens.Spacing.l)
            }
        }
        .padding(.top, Tokens.Spacing.s)
        .padding(.horizontal, Tokens.Size.hitTarget + Tokens.Spacing.l)
    }

    // MARK: Words

    /// The title's subtitle: slicing, a fit problem, the slice, why it can't slice, or the
    /// objects and the printer they fit.
    private var subtitle: Text {
        if Self.objectsOutside(model) > 0, !model.isSlicing {
            return Text("\(Image(systemName: "exclamationmark.triangle.fill")) \(Self.subtitleWords(for: model))")
        }
        return Text(Self.subtitleWords(for: model))
    }

    @MainActor static func objectsOutside(_ model: WorkspaceModel) -> Int {
        model.editor.plate.objects.count(where: { !model.editor.fit(of: $0.id).fits })
    }

    /// Which objects are outside the build volume, by name up to three of them; nil when all fit.
    @MainActor static func fitWarning(for model: WorkspaceModel) -> String? {
        let outside = model.editor.plate.objects.filter { !model.editor.fit(of: $0.id).fits }.map(\.name)
        switch outside.count {
        case 0: return nil
        case 1: return String(localized: "\(outside[0]) is outside the build volume", table: "Plate",
                              comment: "Plate: over the canvas; the name of the object that doesn't fit")
        case 2, 3: return String(localized: "\(outside.formatted(.list(type: .and))) are outside the build volume", table: "Plate",
                                 comment: "Plate: over the canvas; the names of the two or three objects that don't fit")
        default: return String(localized: outsideResource(outside.count))
        }
    }

    @MainActor static func subtitleWords(for model: WorkspaceModel) -> String {
        if case .slicing(let progress, _) = model.slice {
            return String(localized: "Slicing \(progress.formatted(.percent.precision(.fractionLength(0))))", table: "Plate",
                          comment: "Plate: subtitle while slicing, with its progress")
        }
        if let question = model.question { return question }
        let outside = objectsOutside(model)
        if outside > 0 { return String(localized: outsideResource(outside)) }
        if case .failed = model.slice {
            return String(localized: "Couldn't slice: see the inspector", table: "Plate", comment: "Plate: subtitle after a slice failed")
        }
        if let result = model.result, !model.resultIsStale {
            let time = Duration.seconds(result.duration).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))
            return String(localized: "Sliced · \(time)", table: "Plate", comment: "Plate: subtitle once sliced, with the print time")
        }
        if let blocker = model.sliceBlocker { return blocker }
        let count = model.editor.plate.objects.count
        let machine = model.editor.plate.machine.name
        return count == 1
            ? String(localized: "1 object · fits \(machine)", table: "Plate", comment: "Plate: subtitle, one object and the printer it fits")
            : String(localized: "\(count) objects · fits \(machine)", table: "Plate", comment: "Plate: subtitle, the objects and the printer they fit")
    }

    /// The build volume the plate's printer reports over a live connection: the Printer tab's, or
    /// the Print page's own.
    private var reportedVolume: BuildVolume? {
        guard let id = model.printer?.id else { return nil }
        return [livePrinter, handOff.store].compactMap(\.self).filter { $0.printerID == id }
            .compactMap { $0.identity?.buildVolume }.first
    }

    static func smallerWords(printer: String, _ volume: BuildVolume) -> String {
        String(localized: "\(printer) is smaller than this plate: \(Int(volume.x)) × \(Int(volume.y)) × \(Int(volume.z)) mm", table: "Plate",
               comment: "Plate: over the canvas, when the saved printer's own build volume is smaller than the plate's; its name, width × depth × height")
    }

    private static func outsideResource(_ count: Int) -> LocalizedStringResource {
        count == 1
            ? LocalizedStringResource("1 object outside the build volume", table: "Plate", comment: "Plate: one object doesn't fit")
            : LocalizedStringResource("\(count) objects outside the build volume", table: "Plate", comment: "Plate: several objects don't fit")
    }

    // MARK: Actions

    private func importModel(fromLibrary: Bool) {
        importingFromLibrary = fromLibrary
        model.showingImporter = true
    }

    private func toggleInspector() {
        guard !handOff.start.isStarting else { return }
        switch arrangement {
        case .sidePanel: withAnimation(reduceMotion ? nil : .snappy) { sidePanelShown.toggle() }
        default: inspectorShown.toggle()
        }
    }

    /// The inspector at a page: Print… or Export…, or the list to choose from.
    private func open(_ page: WorkspaceModel.InspectorPage) {
        model.show(page)
        if arrangement == .sidePanel { sidePanelShown = true } else { inspectorShown = true }
        if arrangement == .sheet { detent = .large }
    }

    /// A page pushed in the phone's sheet needs more than the smallest detent: an object's numbers
    /// fit at medium, with the plate still in view; lists and Print want the height.
    private func growSheet(for page: WorkspaceModel.InspectorPage?) {
        guard let page else { return }
        let wanted: PresentationDetent = if case .object = page { .medium } else { .large }
        if detent == .height(Self.sheetHeight) || (wanted == .large && detent == .medium) { detent = wanted }
    }

    /// Closes the plate, first asking *Save this plate?* when it has unsaved changes.
    private func close() {
        guard !handOff.start.isStarting else { return }
        if PlateClosePrompt.asks(beforeClosing: model) { askingToSave = true } else { dismiss() }
    }

    /// The close prompt, live only where it can present (on the phone's sheet while it's up).
    private func closePrompt(isActive: Bool) -> PlateClosePrompt {
        PlateClosePrompt(isPresented: isActive ? $askingToSave : .constant(false), objectCount: model.editor.plate.objects.count,
                         error: isActive ? $saveError : .constant(nil),
                         save: {
                             Task {
                                 do {
                                     try await keptPlates.keep(model)
                                     dismiss()
                                 } catch {
                                     saveError = error.localizedDescription
                                 }
                             }
                         },
                         discard: { dismiss() })
    }

    /// The memory warning, live only where it can present, as the close prompt is. Slicing anyway
    /// saves the plate first; one that can't be saved says why and isn't sliced.
    private func memoryPrompt(isActive: Bool) -> PlateMemoryPrompt {
        PlateMemoryPrompt(warning: isActive ? $model.memoryWarning : .constant(nil)) {
            Task {
                do {
                    try await model.sliceAnyway(keepingIn: keptPlates)
                } catch {
                    saveError = error.localizedDescription
                }
            }
        }
    }
}

private extension View {
    /// The Files picker, View in AR and their alerts, live only where they can present: on the
    /// phone's inspector sheet while it's up, on the plate otherwise.
    func plateSheets(_ model: WorkspaceModel, isActive: Bool, libraryFolder: URL?) -> some View {
        @Bindable var model = model
        return arQuickLook(isActive ? $model.arFile : .constant(nil))
            .alert(LocalizedStringResource("This model couldn't be shown in AR", table: "Plate", comment: "Plate: View in AR failed, title"),
                   item: isActive ? $model.arError : .constant(nil)) { _ in
                Button(role: .cancel) {}
            } message: { message in
                Text(message)
            }
            .alert(LocalizedStringResource("Some files couldn't be opened", table: "Plate", comment: "Plate: importing failed, title"),
                   item: isActive ? $model.importError : .constant(nil)) { _ in
                Button(role: .cancel) {}
            } message: { message in
                Text(message)
            }
            .fileImporter(isPresented: isActive ? $model.showingImporter : .constant(false),
                          allowedContentTypes: WorkspaceModel.importTypes, allowsMultipleSelection: true) { result in
                if case .success(let urls) = result { Task { await model.importFiles(urls) } }
            }
            .fileDialogDefaultDirectory(libraryFolder)
    }
}
