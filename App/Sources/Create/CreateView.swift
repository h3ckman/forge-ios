// SPDX-License-Identifier: AGPL-3.0-only
import CaptureKit
import ForgeAI
import ForgeUI
import ModelViewer
import PhotosUI
import ProjectFormat
import ProjectStore
import SwiftUI

/// The Create tab (forge D-45, `docs/create.md`): a live camera kept mostly clear, like
/// Apple's Camera and Measure. Over it sit one status row at the top, and at the bottom one
/// line on where the mode stands, the mode picker (Measure, Scan, Describe, Hybrid, Custom)
/// and the capture bar. Everything else (the mode's controls, its AI level, the description,
/// dimensions with their sources, photos, Save) is in one panel: an inspector column on wide
/// windows, a sheet on narrow ones. Nothing here needs a printer or a projects folder (D-36).
struct CreateView: View {
    @Environment(\.openWorkspace) private var openWorkspace
    @Environment(\.workspaceLayout) private var layout
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.aiServices) private var ai
    @Environment(\.appGuides) private var guides

    @State private var session: CaptureSession
    @State private var camera: LiveCamera?
    private let drawsCamera: Bool

    @State private var showsDetails: Bool
    @State private var isMeasuring = false
    @State private var firstPoint: DepthPoint?
    @State private var measuringNote: LocalizedStringKey?
    @State private var entry: DimensionEntry?
    @State private var localModelPrompt: LocalModelOffer?
    @State private var objectCapture: ObjectCaptureFolders?
    @State private var scanModel: ScanModelSession?
    /// What follows when a full-screen cover finishes dismissing; one cover never presents
    /// while the other is still on screen.
    @State private var afterCover: AfterCover?
    /// The next model is built from the Object Capture images alone (Walk around chosen after
    /// the photos couldn't be matched).
    @State private var objectCaptureOnly = false
    @State private var showsPhotoPicker = false
    @State private var pickedPhotos: [PhotosPickerItem] = []
    @State private var showsPhotoFiles = false
    @State private var isSaving = false
    @State private var savedProject: String?
    @State private var errorMessage: String?
    @State private var previewSize: CGSize = .zero
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    /// A phone on its side. From the size class rather than the measured height, which the
    /// keyboard shrinks below the threshold on smaller phones: switching layout then rebuilt
    /// the description field and dropped its focus while typing (forge-ios#122).
    private var isCompactHeight: Bool { verticalSizeClass == .compact }
    @State private var showsChat = false
    @State private var assistant = TemplateAssistant()
    @State private var showsSuggestion = false
    /// Typing in the description over the camera (Describe and Hybrid).
    @FocusState private var describing: Bool

    /// - Parameters:
    ///   - drawsCamera: `false` in previews and snapshot tests, which show the placeholder.
    ///   - showsDetails: start with the details open; by default they open on wide windows.
    init(session: CaptureSession = CaptureSession(), drawsCamera: Bool = true, showsDetails: Bool? = nil) {
        _session = State(initialValue: session)
        self.drawsCamera = drawsCamera
        _showsDetails = State(initialValue: showsDetails ?? false)
        _detailsChosen = State(initialValue: showsDetails != nil)
    }

    /// Whether the details' visibility was set by the caller or the person, not the layout.
    @State private var detailsChosen: Bool

    var body: some View {
        captureSheets(on: cameraAndControls, active: !panelIsSheet)
        .guideSpotlightHost(paused: isMeasuring || entry != nil || showsChat || showsSuggestion || objectCapture != nil
                            || describing || panelIsSheet)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbar }
        // The panel: a column on regular widths, a sheet on compact ones. A plain sheet rather
        // than the inspector's own sheet, which left `showsDetails` true when swiped away, so
        // the panel wouldn't open again (forge-ios#122).
        .inspector(isPresented: panelBinding(compact: false)) {
            details.inspectorColumnWidth(min: 300, ideal: 360, max: 440)
        }
        .sheet(isPresented: panelBinding(compact: true)) {
            // While the panel is a sheet, the sheets it opens are presented from it: a view
            // can't present a second sheet while its first is up.
            captureSheets(on: details.presentationDetents([.medium, .large]).modifier(SolidSheet()), active: true)
        }
        .localModelPrompt($localModelPrompt, ai: ai, onContinue: suggestWithCurrentModel)
        .onChange(of: ai?.tier, initial: true) { _, tier in
            if let tier { session.tier = tier }
        }
        .onChange(of: session.mode) { _, _ in
            modeChanged()
            guides?.donate("create.modeChanged")
        }
        .onAppear { guides?.donate("create.opened") }
        .onChange(of: cameraIsLive) { _, _ in modeChanged() }
        .fullScreenCover(item: $objectCapture, onDismiss: coverDismissed) { folders in
            ObjectCaptureFlow(images: folders.images, checkpoint: folders.checkpoint) { captured in
                if captured {
                    session.objectCaptureFinished()
                    afterCover = .makeModel
                } else {
                    objectCaptureOnly = false
                }
                objectCapture = nil
            }
        }
        .photosPicker(isPresented: $showsPhotoPicker, selection: $pickedPhotos, matching: .images, preferredItemEncoding: .current)
        .onChange(of: pickedPhotos) { _, items in importPhotos(items) }
        .fileImporter(isPresented: $showsPhotoFiles, allowedContentTypes: [.image], allowsMultipleSelection: true) { result in
            if case .success(let urls) = result { importPhotoFiles(urls) }
        }
        .fullScreenCover(item: $scanModel, onDismiss: coverDismissed) { scan in
            ScanModelView(session: scan, onUse: useScannedModel, onClose: { scanModel = nil },
                          onWalkAround: LiveCamera.supportsObjectCapture ? {
                              afterCover = .walkAround
                              scanModel = nil
                          } : nil)
        }
        .alert("Saved to Projects", isPresented: Binding(get: { savedProject != nil }, set: { if !$0 { savedProject = nil } })) {
            Button("OK") {}
        } message: {
            Text("Saved as “\(savedProject ?? "")”. The next capture starts fresh.")
        }
        .alert("Couldn’t save", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK") {}
        } message: {
            Text(errorMessage ?? "")
        }
        .onChange(of: PanelDefault(layout: layout, sizeClass: horizontalSizeClass), initial: true) { _, wide in
            // Open by default only where the panel is a column beside the camera: a wide phone
            // on its side is still compact, where the panel would cover the camera.
            guard !detailsChosen else { return }
            showsDetails = wide.opensPanel
        }
        .task {
            guard drawsCamera else { return }
            if camera == nil { camera = LiveCamera() }
            await camera?.start()
        }
        .onDisappear { camera?.stop() }
        .onChange(of: scenePhase) { _, phase in
            guard drawsCamera, objectCapture == nil else { return }
            if phase == .active { Task { await camera?.start() } } else { camera?.stop() }
        }
        // A camera reads best with dark chrome around it, whatever the system appearance;
        // the details and sheets follow so they don't wash out over the dark view.
        .environment(\.colorScheme, .dark)
        .toolbarColorScheme(.dark, for: .navigationBar, .tabBar)
    }

    private var cameraAndControls: some View {
        ZStack {
            cameraLayer
                .simultaneousGesture(
                    DragGesture(minimumDistance: 40).onEnded { drag in
                        // Swipe across the camera to change mode, as in the Camera app.
                        guard abs(drag.translation.width) > abs(drag.translation.height) * 2 else { return }
                        withAnimation(.snappy) { session.mode = drag.translation.width < 0 ? session.mode.next : session.mode.previous }
                    }
                )
            if describing {
                // Typing: the camera dims, and a tap on it puts the keyboard away.
                Color.black.opacity(0.4)
                    .ignoresSafeArea()
                    .onTapGesture { describing = false }
                    .accessibilityHidden(true)
            }
            overlays
        }
    }

    private var panelIsSheet: Bool { showsDetails && horizontalSizeClass == .compact }

    /// Naming or typing a measurement, Describe's questions, and a template suggestion, from
    /// wherever is on top: the panel's sheet while it's up, the camera otherwise.
    private func captureSheets(on content: some View, active: Bool) -> some View {
        content
            .sheet(item: Binding(get: { active ? entry : nil }, set: { entry = $0 }),
                   onDismiss: { camera?.clearMarkers() }) { entry in
                DimensionEntrySheet(session: session, entry: entry)
                    .presentationDetents([.medium, .large])
                    .modifier(SolidSheet())
            }
            .sheet(isPresented: Binding(get: { active && showsChat }, set: { showsChat = $0 })) {
                DescribeChat(session: session)
                    .presentationDetents([.medium, .large])
                    .modifier(SolidSheet(background: Color(uiColor: .systemBackground)))
            }
            .sheet(isPresented: Binding(get: { active && showsSuggestion }, set: { showsSuggestion = $0 }),
                   onDismiss: { assistant.cancel() }) {
                TemplateSuggestionSheet(assistant: assistant, onApply: { filled, provider in
                    session.apply(filled, from: provider)
                }, onRetry: suggestTemplate)
                .presentationDetents([.medium, .large])
                .modifier(SolidSheet())
            }
    }

    // MARK: Camera

    @ViewBuilder private var cameraLayer: some View {
        if let camera, camera.backend != .unavailable, camera.access != .denied {
            CameraPreview(camera: camera) { point in
                if isMeasuring { addPoint(at: point) }
            }
            .overlay { if isMeasuring { Reticle().allowsHitTesting(false) } }
            .onGeometryChange(for: CGSize.self) { $0.size } action: { previewSize = $0 }
            .ignoresSafeArea()
            .accessibilityLabel("Camera")
            .accessibilityHint(isMeasuring ? "Double-tap to place a measuring point" : "")
        } else {
            CameraPlaceholder(reason: placeholderReason, isCompactHeight: isCompactHeight)
        }
    }

    private var placeholderReason: CameraPlaceholder.Reason {
        if let camera, camera.access == .denied { return .denied }
        return .noCamera
    }

    private var cameraIsLive: Bool { camera?.isRunning == true }

    // MARK: Overlays

    @ViewBuilder private var overlays: some View {
        if isCompactHeight {
            // A phone on its side: status and the mode's line down the leading edge (the
            // floating tab bar takes the bottom), the mode menu and capture bar trailing.
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 8) {
                    statusRow
                    Spacer(minLength: 0)
                    if showsSummary { summaryBar.frame(maxWidth: 420) }
                }
                Spacer(minLength: 0)
                if !describing {
                    ModePicker(mode: $session.mode, menuOnly: true)
                        .guideSpotlight("create.modes")
                    captureBar(vertical: true)
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
            .ignoresSafeArea(.keyboard, edges: describing ? [] : .bottom)
        } else {
            VStack(spacing: 12) {
                statusRow
                Spacer(minLength: 0)
                if showsSummary { summaryBar.frame(maxWidth: 560) }
                if !describing {
                    ModePicker(mode: $session.mode)
                        .guideSpotlight("create.modes")
                    captureBar(vertical: false)
                }
            }
            .padding()
            // Only typing over the camera moves the controls: the keyboard of the panel's
            // fields (a column beside the camera on iPad) leaves them where they are.
            .ignoresSafeArea(.keyboard, edges: describing ? [] : .bottom)
        }
    }

    /// The one status area: the AI level and what the camera says right now, on one line.
    private var statusRow: some View {
        HStack(alignment: .top, spacing: 8) {
            AIChip(assistance: session.aiAssistance) { openPanel() }
                .guideSpotlight("create.aiControl")
            statusBar
            Spacer(minLength: 0)
        }
    }

    /// The mode's line over the camera, unless the panel already shows beside it. The
    /// description stays over the camera at every width.
    private var showsSummary: Bool {
        session.mode.describesOverCamera || !(showsDetails && horizontalSizeClass == .regular)
    }

    @ViewBuilder private var summaryBar: some View {
        if session.mode.describesOverCamera {
            DescribeBar(session: session, focus: $describing) {
                describing = false
                if session.mode == .describe { showsChat = true } else { openPanel() }
            }
        } else {
            ModeSummaryBar(session: session, onOpen: openPanel,
                           onMakeModel: session.mode == .scan && session.scanSource != nil ? { makeModel() } : nil)
        }
    }

    private var details: some View {
        CaptureDetails(session: session, isSaving: isSaving, onSave: save) {
            modeSection
        } afterDescription: {
            AIAssistanceSection(assistance: $session.aiAssistance, tier: session.tier)
        }
    }

    /// Shows the panel in one presentation only: the column when `compact` is false, the
    /// sheet when it's true.
    private func panelBinding(compact: Bool) -> Binding<Bool> {
        Binding(get: { showsDetails && (horizontalSizeClass == .compact) == compact },
                set: { shown in
                    // Only the presentation in use may close the panel; the other one is
                    // never shown and mustn't hide it.
                    if shown || (horizontalSizeClass == .compact) == compact { showsDetails = shown }
                })
    }

    private var modeSection: some View {
        ModeSection(
            session: session,
            canMeasure: canMeasure,
            onPrompt: { prompt in
                entry = .typed(prompt, noLiDAR: session.mode == .measure && !canMeasure)
            },
            onSuggest: suggestAction,
            onQuestions: { showsChat = true },
            onMakeModel: session.scanSource == nil ? nil : { makeModel() },
            onAddFromPhotos: { showsPhotoPicker = true },
            onAddFromFiles: { showsPhotoFiles = true },
            supportsObjectCapture: LiveCamera.supportsObjectCapture
        )
    }

    private func openPanel() {
        detailsChosen = true
        showsDetails = true
    }

    private var statusBar: some View {
        StatusBar(
            conditions: camera?.conditions ?? CaptureConditions(photoCount: session.record.photos.count),
            backend: cameraIsLive ? camera?.backend : nil,
            measuring: isMeasuring ? (measuringNote ?? (firstPoint == nil ? "Aim at the first point" : "Now the second point")) : nil
        )
    }

    /// Help or Lead, a model ready, and something to go on.
    private var canSuggest: Bool {
        session.aiAssistance >= .help && (ai?.provider != nil || ai?.localModelOffer != nil) && ai?.fillTemplate != nil && !session.description.isEmpty
    }

    private var suggestAction: (() -> Void)? {
        guard canSuggest else { return nil }
        return { suggestTemplate() }
    }

    private func suggestTemplate() {
        // First AI use without Forge's model: offer it, unless Apple's model can answer and
        // the offer was already turned down.
        if let offer = ai?.localModelOffer, !(ai?.provider != nil && ai?.declinedLocalModel == true) {
            localModelPrompt = offer
            return
        }
        suggestWithCurrentModel()
    }

    private func suggestWithCurrentModel() {
        guard let provider = ai?.provider, let feature = ai?.fillTemplate else { return }
        assistant.suggest(for: session, provider: provider, feature: feature)
        showsSuggestion = true
    }

    private var canMeasure: Bool { camera?.canMeasure == true && cameraIsLive }

    private func captureBar(vertical: Bool) -> some View {
        let layout = vertical ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 22))
        let mode = session.mode
        return layout {
            Menu {
                Button("Import a model", systemImage: "square.and.arrow.down") { importFile() }
                Button("Start with a test cube", systemImage: "cube") {
                    openWorkspace.empty(title: String(localized: "New plate"), testCube: true)
                }
            } label: {
                SideButtonLabel(title: "Import", systemImage: "square.and.arrow.down", showsTitle: !vertical)
            } primaryAction: {
                importFile()
            }
            .accessibilityLabel("Import a model")
            .accessibilityHint("STL, 3MF, or OBJ from Files. Hold for more.")

            if mode == .scan || mode == .hybrid {
                Button { toggleMeasuring() } label: {
                    SideButtonLabel(title: "Measure", systemImage: "ruler", isOn: isMeasuring, showsTitle: !vertical)
                }
                .accessibilityLabel(isMeasuring ? "Stop measuring" : "Measure")
                .accessibilityHint(camera?.canMeasure == true ? "Place two points on the camera view" : "Type a measurement")
            } else {
                typeButton(vertical: vertical)
            }

            if mode == .measure {
                ShutterButton(isMeasuring: true, size: vertical ? 60 : 72) {
                    if canMeasure {
                        addPoint(at: CGPoint(x: previewSize.width / 2, y: previewSize.height / 2))
                    } else {
                        entry = .typed(session.prompts.first, noLiDAR: true)
                    }
                }
            } else {
                ShutterButton(isMeasuring: isMeasuring, size: vertical ? 60 : 72) {
                    if isMeasuring { addPoint(at: CGPoint(x: previewSize.width / 2, y: previewSize.height / 2)) } else { takePhoto() }
                }
                .disabled(!cameraIsLive)
                .opacity(cameraIsLive ? 1 : 0.35)
            }

            switch mode {
            case .measure:
                Button { takePhoto() } label: {
                    SideButtonLabel(title: "Photo", systemImage: "camera", showsTitle: !vertical)
                }
                .accessibilityLabel("Take a reference photo")
                .disabled(!cameraIsLive)
                .opacity(cameraIsLive ? 1 : 0.35)
            case .scan, .hybrid:
                if LiveCamera.supportsObjectCapture {
                    Button { startObjectCapture() } label: {
                        SideButtonLabel(title: "Walk around", systemImage: "rotate.3d", showsTitle: !vertical)
                    }
                    .accessibilityLabel("Walk around it with Object Capture")
                    .disabled(session.record.objectCaptureImages != nil)
                }
                if mode == .hybrid { typeButton(vertical: vertical) }
            case .describe:
                Button { showsChat = true } label: {
                    SideButtonLabel(title: "Questions", systemImage: "bubble.left.and.text.bubble.right", showsTitle: !vertical)
                }
                .accessibilityLabel("Answer questions about the part")
            case .custom:
                Button {
                    openPanel()
                } label: {
                    SideButtonLabel(title: "All", systemImage: "list.bullet.rectangle", showsTitle: !vertical)
                }
                .accessibilityLabel("Show all dimensions")
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 8)
        .padding(.horizontal, vertical ? 0 : 8)
        .glassEffect(.regular, in: .capsule)
    }

    private func typeButton(vertical: Bool) -> some View {
        Button { entry = .typed(session.mode == .measure ? session.prompts.first : nil, noLiDAR: false) } label: {
            SideButtonLabel(title: "Type", systemImage: "number", showsTitle: !vertical)
        }
        .accessibilityLabel("Type a measurement")
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Button {
                detailsChosen = true
                showsDetails.toggle()
            } label: {
                Label("Details", systemImage: "list.bullet.rectangle")
            }
            .accessibilityValue(Text("\(session.record.dimensions.count) dimensions, \(session.record.photos.count) photos"))
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button("Save", action: save)
                .disabled(session.isEmpty || isSaving)
        }
    }

    // MARK: Actions

    private func importFile() {
        openWorkspace.empty(title: String(localized: "New plate"), importing: true)
    }

    /// Measure mode measures straight away where it can; other modes start without it.
    private func modeChanged() {
        isMeasuring = session.mode == .measure && canMeasure
        firstPoint = nil
        measuringNote = nil
        camera?.clearMarkers()
    }

    private func toggleMeasuring() {
        guard camera?.canMeasure == true, cameraIsLive else {
            entry = .typed(nil, noLiDAR: camera?.backend != .lidar)
            return
        }
        isMeasuring.toggle()
        firstPoint = nil
        measuringNote = nil
        camera?.clearMarkers()
    }

    private func addPoint(at point: CGPoint) {
        guard let camera, let depth = camera.depthPoint(at: point) else {
            measuringNote = "No depth there. Try a closer spot."
            return
        }
        measuringNote = nil
        camera.addMarker(at: depth)
        guard let first = firstPoint else {
            firstPoint = depth
            return
        }
        let measurement = LiDARMeasurement(first, depth)
        firstPoint = nil
        session.pendingMeasurement = .init(valueMM: measurement.valueMM, toleranceMM: measurement.toleranceMM)
        entry = .naming
    }

    private func takePhoto() {
        guard let camera else { return }
        Task {
            do {
                try session.addPhoto(try await camera.takePhoto())
                session.photoTakenForPrompt()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func startObjectCapture() {
        do {
            let folders = try session.prepareObjectCapture()
            camera?.stop()
            objectCapture = ObjectCaptureFolders(images: folders.images, checkpoint: folders.checkpoint)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Photos picked from the library join the capture's `photos/`, readied for building a
    /// model (`CaptureSession.importPhotos`).
    private func importPhotos(_ items: [PhotosPickerItem]) {
        guard !items.isEmpty else { return }
        pickedPhotos = []
        Task {
            let failures = await session.importPhotos(count: items.count) { index in
                try await items[index].loadTransferable(type: Data.self)
            }
            reportImport(failures)
        }
    }

    /// Photos from Files (any image type) join the capture the same way.
    private func importPhotoFiles(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        Task {
            let failures = await session.importPhotos(count: urls.count) { index in
                let url = urls[index]
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                return try Data(contentsOf: url)
            }
            reportImport(failures)
        }
    }

    private func reportImport(_ failures: [CaptureSession.PhotoImportFailure]) {
        guard !failures.isEmpty else { return }
        errorMessage = failures.contains(.couldNotStore)
            ? String(localized: "^[\(failures.count) photo](inflect: true) couldn’t be added. Check there’s free space on this device.")
            : String(localized: "^[\(failures.count) photo](inflect: true) couldn’t be read as an image and wasn’t added.")
    }

    enum AfterCover {
        case makeModel, walkAround
    }

    private func coverDismissed() {
        let next = afterCover
        afterCover = nil
        switch next {
        case .makeModel:
            makeModel()
        case .walkAround:
            objectCaptureOnly = true
            startObjectCapture()
        case nil:
            Task { await camera?.start() }
        }
    }

    /// Opens Make a model on what the capture has: Object Capture's images or enough photos.
    private func makeModel() {
        let onlyObjectCapture = objectCaptureOnly && session.record.objectCaptureImages != nil
        objectCaptureOnly = false
        guard let source = onlyObjectCapture ? .objectCapture : session.scanSource else {
            Task { await camera?.start() }
            return
        }
        camera?.stop()
        scanModel = ScanModelSession(capture: session, source: source)
    }

    /// The scan was saved as a project with its model in `vN/`: start a fresh capture and put
    /// the model on the plate, slicing into that folder.
    private func useScannedModel(_ saved: ScanModelSession.Saved) {
        scanModel = nil
        savedProject = saved.project.lastPathComponent
        session = CaptureSession()
        camera?.resetCapture()
        isMeasuring = false
        firstPoint = nil
        do {
            let objects = try MeshImport.read(contentsOf: saved.model)
            openWorkspace.with(objects, title: saved.project.lastPathComponent,
                               destination: SliceDestination(location: saved.location, modelFile: saved.model))
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func save() {
        guard !session.isEmpty, !isSaving else { return }
        isSaving = true
        let location = ProjectLocationBookmark().resolve().map(ProjectLocation.chosenFolder) ?? .onThisDevice
        Task {
            defer { isSaving = false }
            do {
                let project = try await session.save(to: location)
                savedProject = project.lastPathComponent
                session = CaptureSession()
                camera?.resetCapture()
                isMeasuring = false
                firstPoint = nil
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}

/// Sheets over the camera are dark like it, on an opaque background: a see-through sheet lets
/// the camera image and the controls under it show behind the text. The scheme is set in the
/// environment, never with `preferredColorScheme`: the inspector's content stays in the
/// window's hierarchy even while it's closed, so its preference darkened the whole window
/// and every other tab with it (forge-ios#103).
private struct SolidSheet: ViewModifier {
    var background = Color(uiColor: .systemGroupedBackground)

    func body(content: Content) -> some View {
        content
            .environment(\.colorScheme, .dark)
            .presentationBackground(background)
    }
}

/// Whether the panel starts open: on expanded and large windows with a regular size class.
private struct PanelDefault: Equatable {
    let layout: WorkspaceLayout
    let sizeClass: UserInterfaceSizeClass?

    var opensPanel: Bool { (layout == .expanded || layout == .large) && sizeClass != .compact }
}

struct ObjectCaptureFolders: Identifiable {
    let images: URL
    let checkpoint: URL
    var id: URL { images }
}

// MARK: - Pieces

/// Shown where the camera would be: in the Simulator, on a device without a camera, or when
/// camera access is off. Describing, typing measurements, and importing still work.
struct CameraPlaceholder: View {
    enum Reason { case noCamera, denied }
    let reason: Reason
    /// A phone in landscape: just the title, under the describe card.
    var isCompactHeight = false

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(white: 0.16), Color(white: 0.06)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            VStack(spacing: 10) {
                if !isCompactHeight {
                    Image(systemName: reason == .denied ? "video.slash" : "camera")
                        .font(.system(size: 40, weight: .light))
                        .accessibilityHidden(true)
                }
                Text(reason == .denied ? "Camera access is off" : "No camera here")
                    .font(.headline)
                if !isCompactHeight {
                    Text(reason == .denied
                         ? "Turn on camera access in Settings to photograph and measure. You can still describe the part, type its measurements, or import a file."
                         : "Describe the part, type its measurements, or import a file. Photos, measuring, and Object Capture use the camera on iPhone and iPad.")
                        .font(.subheadline)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 360)
                }
                if reason == .denied, let url = URL(string: UIApplication.openSettingsURLString) {
                    Link("Open Settings", destination: url)
                        .buttonStyle(.glass)
                }
            }
            .foregroundStyle(.white.opacity(0.85))
            .padding()
            .padding(.top, isCompactHeight ? 140 : 0)
            .padding(.bottom, isCompactHeight ? 0 : 160)
            .accessibilityElement(children: .combine)
        }
    }
}

/// The crosshair in the middle of the view while measuring, as in Apple's Measure.
private struct Reticle: View {
    var body: some View {
        ZStack {
            Circle().stroke(.white, lineWidth: 2).frame(width: 28, height: 28)
            Circle().fill(.white).frame(width: 4, height: 4)
        }
        .shadow(radius: 2)
        .accessibilityHidden(true)
    }
}

private struct ShutterButton: View {
    let isMeasuring: Bool
    var size: CGFloat = 72
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle().strokeBorder(.white, lineWidth: 4).frame(width: size, height: size)
                if isMeasuring {
                    Image(systemName: "plus").font(.title.weight(.semibold)).foregroundStyle(.white)
                } else {
                    Circle().fill(.white).frame(width: size - 14, height: size - 14)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isMeasuring ? "Add measuring point" : "Take photo")
    }
}

private struct SideButtonLabel: View {
    let title: LocalizedStringKey
    let systemImage: String
    var isOn = false
    var showsTitle = true

    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: systemImage)
                .font(.title3)
                .frame(width: 40, height: 40)
                .background(isOn ? AnyShapeStyle(.tint) : AnyShapeStyle(.clear), in: .circle)
            if showsTitle { Text(title).font(.caption2) }
        }
        .foregroundStyle(.white)
        .frame(minWidth: 44, minHeight: 44)
        .contentShape(.rect)
    }
}

/// Indicators along the top: what to fix (light, distance, steadiness, angles), the photo
/// count, the distance with LiDAR, and what to do next while measuring. One line: when it
/// doesn't fit, the counts go first, then all but the most important item, never cut words.
private struct StatusBar: View {
    let conditions: CaptureConditions
    let backend: LiveCamera.Backend?
    let measuring: LocalizedStringKey?

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { urgent; counts }
            HStack(spacing: 8) { urgent }
            HStack(spacing: 8) { first }
            Color.clear.frame(width: 0, height: 0)
        }
    }

    @ViewBuilder private var urgent: some View {
        if let measuring {
            Pill(text: Text(measuring), systemImage: "ruler", prominent: true)
        }
        ForEach(conditions.hints, id: \.self) { hint in
            Pill(text: Text(Self.text(for: hint)), systemImage: Self.symbol(for: hint), prominent: true)
        }
    }

    @ViewBuilder private var first: some View {
        if let measuring {
            Pill(text: Text(measuring), systemImage: "ruler", prominent: true)
        } else if let hint = conditions.hints.first {
            Pill(text: Text(Self.text(for: hint)), systemImage: Self.symbol(for: hint), prominent: true)
        }
    }

    @ViewBuilder private var counts: some View {
        if conditions.photoCount > 0 {
            Pill(text: Text("^[\(conditions.photoCount) photo](inflect: true)"), systemImage: "photo.on.rectangle")
        }
        if backend == .lidar, let distance = conditions.centerDistance {
            Pill(text: Text("\(Int((distance * 100).rounded())) cm"), systemImage: "camera.metering.matrix")
                .accessibilityLabel(Text("LiDAR: \(Int((distance * 100).rounded())) centimeters away"))
        }
        if conditions.coverage.center != nil {
            Pill(text: Text("\(conditions.coverage.sectors.count) of \(AngleCoverage.sectorCount) sides"), systemImage: "circle.dashed")
        }
    }

    static func text(for hint: CaptureHint) -> LocalizedStringKey {
        switch hint {
        case .moreLight: "More light"
        case .moveCloser: "Move closer"
        case .moveBack: "Move back"
        case .holdSteady: "Hold steady"
        case .moreAngles(let missing): "\(missing) more sides"
        }
    }

    static func symbol(for hint: CaptureHint) -> String {
        switch hint {
        case .moreLight: "lightbulb.max"
        case .moveCloser: "arrow.down.right.and.arrow.up.left"
        case .moveBack: "arrow.up.left.and.arrow.down.right"
        case .holdSteady: "hand.raised"
        case .moreAngles: "rotate.3d"
        }
    }
}

private struct Pill: View {
    let text: Text
    let systemImage: String
    var prominent = false

    var body: some View {
        Label { text } icon: { Image(systemName: systemImage) }
            .font(.footnote.weight(prominent ? .semibold : .regular))
            .fixedSize()
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .glassEffect(prominent ? .regular.tint(.yellow.opacity(0.5)) : .regular, in: .capsule)
    }
}
