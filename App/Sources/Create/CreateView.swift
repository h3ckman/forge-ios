// SPDX-License-Identifier: AGPL-3.0-only
import CaptureKit
import ForgeAI
import ForgeUI
import ModelViewer
import PhotosUI
import ProjectFormat
import ProjectStore
import SwiftUI

/// The Create tab (forge D-45, `docs/create.md`): a live camera with overlays and a mode
/// carousel (Measure, Scan, Describe, Hybrid, Custom), each with its AI level. Describe the
/// part, measure with LiDAR, answer the dimension prompts, take photos, start Object Capture,
/// or import a file, all from the same view. Details (dimensions with their sources, photos,
/// Save) sit in an inspector: a column on wide windows, a sheet on narrow ones. Nothing here
/// needs a printer or a projects folder (D-36).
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
    @State private var isCompactHeight = false
    @State private var showsChat = false
    @State private var assistant = TemplateAssistant()
    @State private var showsSuggestion = false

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
        ZStack {
            cameraLayer
                .simultaneousGesture(
                    DragGesture(minimumDistance: 40).onEnded { drag in
                        // Swipe across the camera to change mode, as in the Camera app.
                        guard abs(drag.translation.width) > abs(drag.translation.height) * 2 else { return }
                        withAnimation(.snappy) { session.mode = drag.translation.width < 0 ? session.mode.next : session.mode.previous }
                    }
                )
            overlays
        }
        .guideSpotlightHost(paused: isMeasuring || entry != nil || showsChat || showsSuggestion || objectCapture != nil)
        .onGeometryChange(for: Bool.self) { WorkspaceLayout.isCompactHeight($0.size.height) } action: { isCompactHeight = $0 }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbar }
        .inspector(isPresented: $showsDetails) {
            CaptureDetails(session: session, isSaving: isSaving, onSave: save)
                .inspectorColumnWidth(min: 300, ideal: 360, max: 440)
                .presentationDetents([.medium, .large])
                .modifier(DarkWhenPresented(isPresentation: horizontalSizeClass == .compact))
        }
        .sheet(item: $entry, onDismiss: { camera?.clearMarkers() }) { entry in
            DimensionEntrySheet(session: session, entry: entry)
                .presentationDetents([.medium, .large])
                .preferredColorScheme(.dark)
        }
        .sheet(isPresented: $showsChat) {
            DescribeChat(session: session)
                .presentationDetents([.medium, .large])
                .preferredColorScheme(.dark)
        }
        .sheet(isPresented: $showsSuggestion, onDismiss: { assistant.cancel() }) {
            TemplateSuggestionSheet(assistant: assistant, onApply: { filled, provider in
                session.apply(filled, from: provider)
            }, onRetry: suggestTemplate)
            .presentationDetents([.medium, .large])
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
        .onChange(of: layout, initial: true) { _, layout in
            guard !detailsChosen else { return }
            showsDetails = layout == .expanded || layout == .large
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
            // A phone in landscape: the card under the navigation bar (the floating tab bar
            // takes the bottom), the modes and the capture bar on the trailing edge.
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 8) {
                    modeCard.frame(maxWidth: 520)
                    topBar
                    Spacer(minLength: 0)
                }
                Spacer(minLength: 0)
                ModeCarousel(mode: $session.mode, vertical: true)
                    .guideSpotlight("create.modes")
                captureBar(vertical: true)
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
        } else {
            VStack(spacing: 12) {
                topBar
                Spacer(minLength: 0)
                modeCard.frame(maxWidth: 560)
                ModeCarousel(mode: $session.mode)
                    .guideSpotlight("create.modes")
                captureBar(vertical: false)
            }
            .padding()
        }
    }

    private var topBar: some View {
        HStack(alignment: .top, spacing: 8) {
            AIControl(assistance: $session.aiAssistance, tier: session.tier)
                .guideSpotlight("create.aiControl")
            statusBar
            Spacer(minLength: 0)
        }
    }

    /// What sits above the carousel: the part each mode is about, with the mode's tip the
    /// first time it shows.
    private var modeCard: some View {
        VStack(spacing: 8) {
            GuideTipView("create.mode.\(session.mode.rawValue)")
            modeCardBody
        }
    }

    @ViewBuilder private var modeCardBody: some View {
        switch session.mode {
        case .measure:
            MeasureGuideCard(session: session, canMeasure: canMeasure, onPrompt: { entry = .typed($0, noLiDAR: !canMeasure) })
        case .scan:
            ScanTipsCard(photoCount: session.record.photos.count, photosBeingAdded: session.photosBeingAdded, objectCaptureDone: session.record.objectCaptureImages != nil,
                         supportsObjectCapture: LiveCamera.supportsObjectCapture,
                         prompt: session.coveragePrompt,
                         onMakeModel: session.scanSource == nil ? nil : { makeModel() },
                         onAddFromPhotos: { showsPhotoPicker = true },
                         onAddFromFiles: { showsPhotoFiles = true })
        case .describe:
            DescribeLauncherCard(description: session.description, assistance: session.aiAssistance) { showsChat = true }
        case .hybrid:
            DescribeCard(
                session: session,
                note: session.aiAssistance == .off && session.tier == .none
                    ? String(localized: "AI fills gaps and corrects here once it’s available. Everything else works now.") : nil,
                onPrompt: { entry = .typed($0) },
                onSuggest: suggestAction
            )
        case .custom:
            CustomCard(session: session)
        }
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
                    detailsChosen = true
                    showsDetails = true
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

/// Sheets over the camera are dark like it. `preferredColorScheme` sets the scheme of the
/// presentation it's in, so it's only used where the view is presented (the inspector is a
/// sheet in compact width and a column otherwise, where it would darken the whole window).
private struct DarkWhenPresented: ViewModifier {
    let isPresentation: Bool
    func body(content: Content) -> some View {
        if isPresentation { content.preferredColorScheme(.dark) } else { content }
    }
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

/// The describe field with its chips: ways to start while it's empty, then the dimensions
/// that matter for what was described.
struct DescribeCard: View {
    @Bindable var session: CaptureSession
    var note: String?
    let onPrompt: (DimensionPrompt) -> Void
    /// Asks the AI for a template (Help mode); `nil` when AI is off or not ready.
    var onSuggest: (() -> Void)?
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            TextField("Describe the part (type or dictate)", text: $session.description, axis: .vertical)
                .lineLimit(1...3)
                .focused($focused)
                .submitLabel(.done)
                .onChange(of: session.description) { _, text in
                    if text.hasSuffix("\n") { session.description = String(text.dropLast()); focused = false }
                }
                .accessibilityLabel("Description")
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    if session.description.isEmpty {
                        ForEach(DescriptionStarter.allCases, id: \.self) { starter in
                            Button(starter.title) {
                                session.description = starter.text
                                focused = true
                            }
                        }
                    } else {
                        if let onSuggest {
                            Button("Suggest a template", systemImage: "sparkles", action: onSuggest)
                                .tint(.purple)
                                .accessibilityHint("AI proposes a template and values; you choose what to keep")
                        }
                        ForEach(session.prompts) { prompt in
                            Button(prompt.question, systemImage: "ruler") { onPrompt(prompt) }
                                .accessibilityHint("Type this measurement")
                        }
                    }
                }
                .buttonStyle(.glass)
                .controlSize(.small)
            }
            .scrollIndicators(.hidden)
            if let note {
                Label(note, systemImage: "sparkles")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(12)
        .glassEffect(.regular, in: .rect(cornerRadius: 22))
    }
}

/// Indicators along the top: what to fix (light, distance, steadiness, angles), the photo
/// count, the distance with LiDAR, and what to do next while measuring.
private struct StatusBar: View {
    let conditions: CaptureConditions
    let backend: LiveCamera.Backend?
    let measuring: LocalizedStringKey?

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { items }
            ScrollView(.horizontal) { HStack(spacing: 8) { items } }.scrollIndicators(.hidden)
        }
    }

    @ViewBuilder private var items: some View {
        if let measuring {
            Pill(text: Text(measuring), systemImage: "ruler", prominent: true)
        }
        ForEach(conditions.hints, id: \.self) { hint in
            Pill(text: Text(Self.text(for: hint)), systemImage: Self.symbol(for: hint), prominent: true)
        }
        if conditions.photoCount > 0 {
            Pill(text: Text("^[\(conditions.photoCount) photo](inflect: true)"), systemImage: "photo.on.rectangle")
        }
        if backend == .lidar, let distance = conditions.centerDistance {
            Pill(text: Text("\(Int((distance * 100).rounded())) cm away"), systemImage: "camera.metering.matrix")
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
        case .moreAngles(let missing): "Photos from \(missing) more sides"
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
            .lineLimit(1)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .glassEffect(prominent ? .regular.tint(.yellow.opacity(0.5)) : .regular, in: .capsule)
    }
}
