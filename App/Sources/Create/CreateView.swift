// SPDX-License-Identifier: AGPL-3.0-only
import CaptureKit
import ForgeAI
import ForgeUI
import ModelViewer
import PhotosUI
import ProjectFormat
import ProjectStore
import SwiftUI

/// Which page Create shows: the typing page, or the camera.
enum CreatePage: String {
    case typing, camera

    /// Where the last page shown is kept: Create opens on the camera, then the way it was last
    /// left, so someone who only types stays on the typing page (forge D-45, forge-ios#175).
    static let defaultsKey = "create.page"

    static var lastShown: CreatePage {
        UserDefaults.standard.string(forKey: defaultsKey).flatMap(CreatePage.init(rawValue:)) ?? .camera
    }
}

/// The Create tab (forge D-45 update, `docs/features/create.md`): two goals, Part and Scan, on two
/// pages that share one capture. The camera page comes first; *Type* switches to the typing
/// page (`TypingPage`, no camera) and *Camera* back, keeping everything. The camera page keeps
/// four rows at the bottom (the describe field, Part · Scan, the capture bar with the
/// goal's tools, the tab bar) and *Type*, full screen and *Save* at the top; the rest is in a
/// panel titled with the description: an inspector column on wide windows, a sheet on
/// narrow ones. Nothing here needs a printer or a projects folder (D-36).
struct CreateView: View {
    @Environment(\.openWorkspace) private var openWorkspace
    @Environment(\.workspaceLayout) private var layout
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.aiServices) private var ai

    @State private var session: CaptureSession
    @State private var page: CreatePage
    /// Whether the page shown is remembered; previews and tests pick theirs.
    private let remembersPage: Bool
    @State private var camera: LiveCamera?
    private let drawsCamera: Bool

    @State private var showsDetails: Bool
    /// Whether the panel's visibility was set by the caller or the person, not the layout.
    @State private var detailsChosen: Bool
    @State private var isFullScreen: Bool
    @State private var isMeasuring = false
    @State private var firstPoint: DepthPoint?
    @State private var measuringNote: LocalizedStringKey?
    /// Where a tap focused the camera, shown briefly.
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
    @State private var isMaking = false
    /// What just happened, said once over the camera: a photo kept, sizes added.
    @State private var notice: CameraNotice?
    /// A white flash over the camera as a photo is taken, as the Camera app does.
    @State private var flash = false
    @State private var savedProject: String?
    @State private var errorMessage: String?
    @State private var previewSize: CGSize = .zero
    /// Where a tap focused (Scan's photo mode, E4); it fades unless locked.
    @State private var focusMark: FocusMark?
    /// Black over the preview while the camera changes engine with the goal, hiding the swap.
    @State private var switchingEngine = false
    /// Lens state for previews and snapshots, which have no camera.
    private let previewPhotoControls: PhotoControls?
    @State private var showsChat = false
    @State private var assistant = TemplateAssistant()
    @State private var showsSuggestion = false
    /// Typing in the describe field over the camera.
    @FocusState private var describing: Bool

    /// A phone on its side. From the size class rather than the measured height, which the
    /// keyboard shrinks below the threshold on smaller phones: switching layout then rebuilt
    /// the description field and dropped its focus while typing (forge-ios#122).
    private var isCompactHeight: Bool { verticalSizeClass == .compact }

    /// - Parameters:
    ///   - page: the page to show; by default the one last shown (`CreatePage.lastShown`).
    ///   - drawsCamera: `false` in previews and snapshot tests, which show the placeholder.
    ///   - showsDetails: start with the panel open; by default it opens on wide windows.
    ///   - fullScreen, measuring: start the camera page full screen, or measuring (previews and
    ///     tests).
    ///   - photoControls, focusMark: Scan's lens row and a focus square without a camera
    ///     (previews and tests).
    init(session: CaptureSession = CaptureSession(), page: CreatePage? = nil, drawsCamera: Bool = true,
         showsDetails: Bool? = nil, fullScreen: Bool = false, measuring: Bool = false,
         photoControls: PhotoControls? = nil, focusMark: FocusMark? = nil) {
        previewPhotoControls = photoControls
        _focusMark = State(initialValue: focusMark)
        _session = State(initialValue: session)
        _page = State(initialValue: page ?? CreatePage.lastShown)
        remembersPage = page == nil
        self.drawsCamera = drawsCamera
        _showsDetails = State(initialValue: showsDetails ?? false)
        _detailsChosen = State(initialValue: showsDetails != nil)
        _isFullScreen = State(initialValue: fullScreen)
        _isMeasuring = State(initialValue: measuring)
    }

    var body: some View {
        Group {
            switch page {
            case .typing: typingPage
            case .camera: cameraPage
            }
        }
        .localModelPrompt($localModelPrompt, ai: ai, onContinue: suggestWithCurrentModel)
        .onChange(of: ai?.tier, initial: true) { _, tier in
            if let tier { session.tier = tier }
        }
        .onChange(of: session.goal) { _, _ in
            goalChanged()
            CaptureGoal.changed.sendDonation()
        }
        .onChange(of: [session.goal == .part, isMeasuring, isFullScreen, arCamera != nil], initial: true) { updateDepthOverlay() }
        .onChange(of: page) { _, page in
            if remembersPage { UserDefaults.standard.set(page.rawValue, forKey: CreatePage.defaultsKey) }
        }
        .fullScreenCover(item: $objectCapture, onDismiss: coverDismissed) { folders in
            ObjectCaptureFlow(images: folders.images, checkpoint: folders.checkpoint,
                              size: .lidar(in: session.record.dimensions)) { outcome in
                switch outcome {
                case .captured(let walkAround, let then):
                    session.objectCaptureFinished(walkAround)
                    switch then {
                    case .makeModel: afterCover = .makeModel(build: true)
                    case .review: afterCover = .makeModel(build: false)
                    case .addPhotos(let source):
                        objectCaptureOnly = false
                        afterCover = .addPhotos(source)
                    }
                case .cancelled:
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
                          } : nil,
                          onAddPhotos: { source in
                              afterCover = .addPhotos(source)
                              scanModel = nil
                          })
        }
        .alert("Saved to Library", isPresented: Binding(get: { savedProject != nil }, set: { if !$0 { savedProject = nil } })) {
            Button("OK") {}
        } message: {
            Text("Saved as “\(savedProject ?? "")”. The next capture starts fresh.")
        }
        .alert("Couldn’t save", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK") {}
        } message: {
            Text(errorMessage ?? "")
        }
        // The camera runs only on the camera page: the typing page never asks for it.
        .task(id: page) {
            guard drawsCamera, page == .camera else {
                camera?.stop()
                return
            }
            if camera == nil { camera = LiveCamera(goal: CameraGoal(session.goal)) }
            await camera?.start()
        }
        .onDisappear { camera?.stop() }
        .onChange(of: scenePhase) { _, phase in
            guard drawsCamera, page == .camera, objectCapture == nil else { return }
            if phase == .active { Task { await camera?.start() } } else { camera?.stop() }
        }
    }

    // MARK: The typing page

    private var typingPage: some View {
        captureSheets(on: TypingPage(session: session, isSaving: isSaving, isMaking: isMaking, onSuggest: suggestAction,
                                     onMakeIt: session.goal == .part || session.scanSource != nil ? { makeIt() } : nil,
                                     onSave: save, onCamera: { switchTo(.camera) }),
                      active: true, dark: false)
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { switchTo(.camera) } label: {
                    // Named as well as drawn: a toolbar shows a Label as its icon alone.
                    HStack(spacing: 6) {
                        Image(systemName: "camera")
                        Text("Camera")
                    }
                }
                .accessibilityHint("Switches to the camera, keeping what you typed")
            }
            ToolbarItem(placement: .topBarTrailing) { addMenu }
        }
    }

    /// Create's ＋: a plate to start from, a file, or the test cube.
    private var addMenu: some View {
        Menu {
            Button("New Plate", systemImage: "square.dashed") {
                openWorkspace.empty(title: String(localized: "New plate"))
            }
            Button("Import a File", systemImage: "square.and.arrow.down") { importFile() }
            Button("Test Cube", systemImage: "cube") {
                openWorkspace.empty(title: String(localized: "New plate"), testCube: true)
            }
        } label: {
            Label("Add", systemImage: "plus")
        }
    }

    private func switchTo(_ new: CreatePage) {
        describing = false
        if new == .typing {
            stopMeasuring()
            isFullScreen = false
        }
        withAnimation(.snappy) { page = new }
    }

    // MARK: The camera page

    private var cameraPage: some View {
        captureSheets(on: cameraAndControls, active: !panelIsSheet, dark: true)
        // The page draws its own top row over the camera, as the Camera app does.
        .toolbar(.hidden, for: .navigationBar)
        .toolbar(isFullScreen ? .hidden : .visible, for: .tabBar)
        .statusBarHidden(isFullScreen)
        .hidesPrintBar()
        .sensoryFeedback(.success, trigger: notice?.id) { _, new in new != nil }
        .cameraClicks(camera, isMeasuring: isMeasuring, isCovered: cameraIsCovered) { action in
            switch action {
            case .addPoint: addPointInTheMiddle()
            case .takePhoto: takePhoto()
            case .ignore: break
            }
        }
        // The panel: a column on regular widths, a sheet on compact ones. A plain sheet rather
        // than the inspector's own sheet, which left `showsDetails` true when swiped away, so
        // the panel wouldn't open again (forge-ios#122).
        .inspector(isPresented: panelBinding(compact: false)) {
            details(inColumn: true).inspectorColumnWidth(min: 300, ideal: 360, max: 440)
        }
        .sheet(isPresented: panelBinding(compact: true)) {
            // While the panel is a sheet, the sheets it opens are presented from it: a view
            // can't present a second sheet while its first is up.
            captureSheets(on: details(inColumn: false).presentationDetents([.medium, .large]).modifier(SolidSheet(dark: true)), active: true, dark: true)
        }
        .onChange(of: PanelDefault(layout: layout, sizeClass: horizontalSizeClass), initial: true) { _, wide in
            // Open by default only where the panel is a column beside the camera: a wide phone
            // on its side is still compact, where the panel would cover the camera.
            guard !detailsChosen else { return }
            showsDetails = wide.opensPanel
        }
        // A camera reads best with dark chrome around it, whatever the system appearance;
        // the panel and sheets follow so they don't wash out over the dark view.
        .environment(\.colorScheme, .dark)
        .toolbarColorScheme(.dark, for: .tabBar)
    }

    private var cameraAndControls: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            cameraLayer
                .simultaneousGesture(
                    DragGesture(minimumDistance: 40).onEnded { drag in
                        // Swipe across the camera to switch goal, as in the Camera app.
                        guard !isMeasuring, !isFullScreen,
                              abs(drag.translation.width) > abs(drag.translation.height) * 2 else { return }
                        withAnimation(.snappy) { session.goal = drag.translation.width < 0 ? .scan : .part }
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

    private var panelIsSheet: Bool { showsDetails && horizontalSizeClass == .compact && !isFullScreen }

    /// Naming or typing a measurement, the questions, and the AI's suggestion, from wherever
    /// is on top: the panel's sheet while it's up, the page otherwise.
    private func captureSheets(on content: some View, active: Bool, dark: Bool) -> some View {
        content
            .sheet(item: Binding(get: { active ? entry : nil }, set: { entry = $0 }),
                   onDismiss: { camera?.clearMarkers() }) { entry in
                DimensionEntrySheet(session: session, entry: entry)
                    .presentationDetents([.medium, .large])
                    .modifier(SolidSheet(dark: dark))
            }
            .sheet(isPresented: Binding(get: { active && showsChat }, set: { showsChat = $0 })) {
                DescribeChat(session: session)
                    .presentationDetents([.medium, .large])
                    .modifier(SolidSheet(dark: dark, background: Color(uiColor: .systemBackground)))
            }
            .sheet(isPresented: Binding(get: { active && showsSuggestion }, set: { showsSuggestion = $0 }),
                   onDismiss: { assistant.cancel() }) {
                TemplateSuggestionSheet(assistant: assistant, onApply: { filled, provider in
                    session.markForReview(session.apply(filled, from: provider))
                }, onRetry: suggestTemplate)
                .presentationDetents([.medium, .large])
                .modifier(SolidSheet(dark: dark))
            }
    }

    // MARK: Camera

    /// The live preview once camera access is granted; until then a placeholder, so the page
    /// and its controls draw at once and the permission alert comes over a finished page.
    /// The preview is clear until the camera has started, and the camera fades in over the
    /// same placeholder (forge-ios#230).
    @ViewBuilder private var cameraLayer: some View {
        if let camera, camera.backend != .unavailable, camera.access == .granted {
            CameraPreview(camera: camera, onTap: { point in
                if isFullScreen {
                    leaveFullScreen()
                } else if isMeasuring {
                    addPoint(at: point)
                } else {
                    tappedCamera(at: point)
                }
            }, onLongPress: { point in
                if !isFullScreen && !isMeasuring { focus(at: point, lock: true) }
            })
            .background { CameraPlaceholder(reason: .starting, isCompactHeight: isCompactHeight) }
            .overlay { if isMeasuring { Reticle().allowsHitTesting(false) } }
            .overlay { depthOverlay }
            .overlay { focusSquare }
            .overlay { Color.black.opacity(switchingEngine ? 1 : 0).allowsHitTesting(false) }
            .overlay { Color.white.opacity(flash ? 0.7 : 0).allowsHitTesting(false) }
            .onGeometryChange(for: CGSize.self) { $0.size } action: { previewSize = $0 }
            .ignoresSafeArea()
            .accessibilityLabel("Camera")
            .accessibilityHint(isMeasuring ? "Double-tap to place a measuring point" : "")
        } else {
            CameraPlaceholder(reason: placeholderReason, isCompactHeight: isCompactHeight)
                .opacity(isFullScreen ? 0.6 : 1)
                .contentShape(.rect)
                .onTapGesture { if isFullScreen { leaveFullScreen() } }
                .overlay { focusSquare }
        }
    }

    @ViewBuilder private var focusSquare: some View {
        if let focusMark, !isMeasuring {
            FocusSquare(mark: focusMark)
                .ignoresSafeArea()
                .transition(.opacity)
        }
    }

    /// Scan's lens state, from the running engine (AVFoundation) or the preview's.
    private var photoControls: PhotoControls? {
        session.goal == .scan ? (camera?.photoControls ?? previewPhotoControls) : nil
    }

    /// Focuses where tapped; a long press locks focus and exposure there for a series. A tap
    /// after a lock lets them follow the scene again.
    private func focus(at point: CGPoint, lock: Bool) {
        guard let camera else { return }
        if !lock, focusMark?.locked == true {
            camera.unlockFocus()
        }
        guard camera.focus(at: point, lock: lock) else { return }
        let mark = FocusMark(point: point, locked: lock)
        withAnimation(.easeOut(duration: 0.15)) { focusMark = mark }
        guard !lock else { return }
        Task {
            try? await Task.sleep(for: .seconds(1.5))
            if focusMark?.id == mark.id { withAnimation { focusMark = nil } }
        }
    }

    // MARK: Depth over the camera (docs/plans/create-camera.md, E1, E2, E6)

    /// Part's ARKit camera, which draws the mesh and finds the object in focus.
    private var arCamera: ARCamera? { camera?.currentEngine as? ARCamera }

    @ViewBuilder private var depthOverlay: some View {
        if let arCamera, session.goal == .part, !isMeasuring {
            ObjectInFocusLayer(tracker: arCamera.objectInFocus, showsUse: !isFullScreen) { size in
                used(size)
            }
        }
    }

    /// Off while measuring and in Scan; the mesh also goes in full screen when frames drop.
    private func updateDepthOverlay() {
        arCamera?.showsDepthOverlay = session.goal == .part && !isMeasuring
        arCamera?.isFullScreen = isFullScreen
    }

    /// A tap, not measuring: in Part the object there comes into focus; the lens focuses
    /// there wherever the engine can (ARKit's only with tap to focus on).
    private func tappedCamera(at point: CGPoint) {
        if let arCamera, session.goal == .part { arCamera.focusObject(at: point) }
        focus(at: point, lock: false)
    }

    private var placeholderReason: CameraPlaceholder.Reason {
        guard drawsCamera else { return .noCamera }
        guard let camera else { return .starting }
        if camera.backend == .unavailable { return .noCamera }
        if camera.access == .denied { return .denied }
        return .starting
    }

    private var cameraIsLive: Bool { camera?.isRunning == true }

    // MARK: Over the camera

    @ViewBuilder private var overlays: some View {
        if isFullScreen {
            // Only the camera and the shutter; the small button or a tap on the camera restores.
            VStack {
                HStack {
                    Spacer()
                    Button { leaveFullScreen() } label: {
                        Image(systemName: "arrow.down.right.and.arrow.up.left")
                            .font(.footnote.weight(.semibold))
                            .frame(width: 36, height: 36)
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .accessibilityLabel("Leave full screen")
                }
                Spacer()
                shutter(size: 72)
            }
            .padding()
        } else if isCompactHeight {
            landscapeOverlays
        } else {
            VStack(spacing: 12) {
                VStack(spacing: 10) {
                    topRow
                    hint
                }
                // On regular widths the tab bar floats at the top of the window; the page has
                // no navigation bar to keep the row clear of it.
                .padding(.top, horizontalSizeClass == .regular ? 56 : 0)
                Spacer(minLength: 0)
                if !isMeasuring {
                    bottomRows
                }
                if !describing {
                    captureBar(vertical: false)
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 8)
            // Only typing over the camera moves the controls: the keyboard of the panel's
            // fields (a column beside the camera on iPad) leaves them where they are.
            .ignoresSafeArea(.keyboard, edges: describing ? [] : .bottom)
        }
    }

    /// A phone on its side (round 3, 5.9): the describe field moves up beside *Type*; the
    /// tools and the goals stand on the trailing edge, clear of the tab bar.
    private var landscapeOverlays: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top, spacing: 10) {
                    if isMeasuring {
                        measuringLeading
                    } else {
                        typeButton
                        DescribeBar(session: session, focus: $describing, onOpen: openPanel)
                            .frame(maxWidth: 440)
                    }
                    Spacer(minLength: 0)
                    topTrailing
                }
                if describing { promptChips }
                hint.frame(maxWidth: .infinity)
                Spacer(minLength: 0)
                if !describing && !isMeasuring {
                    lensRow
                    scanStatus
                }
            }
            if !describing {
                captureBar(vertical: true)
                    .frame(maxHeight: .infinity)
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .ignoresSafeArea(.keyboard)
    }

    /// *Type* · full screen · *Save*; while measuring, *Undo* · *Done*.
    private var topRow: some View {
        HStack(spacing: 10) {
            if isMeasuring { measuringLeading } else { typeButton }
            Spacer(minLength: 0)
            topTrailing
        }
    }

    private var typeButton: some View {
        CameraTopButton(title: "Type", systemImage: "keyboard") { switchTo(.typing) }
            .accessibilityHint("Switches to the typing page, keeping everything")
    }

    @ViewBuilder private var measuringLeading: some View {
        if firstPoint != nil || session.lastMeasurement != nil {
            CameraTopButton(title: "Undo", systemImage: "arrow.uturn.backward") { undoMeasuring() }
                .accessibilityHint(firstPoint != nil ? "Removes the first point" : "Removes the last measurement")
        }
    }

    @ViewBuilder private var topTrailing: some View {
        if isMeasuring {
            CameraTopButton(title: "Done", prominent: true) { stopMeasuring() }
                .accessibilityHint("Stops measuring")
        } else {
            Button { enterFullScreen() } label: {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .font(.subheadline.weight(.semibold))
                    .frame(width: 32, height: 32)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .accessibilityLabel("Full screen")
            .accessibilityHint("Hides everything but the camera and the shutter")
            if session.goal == .part {
                // Make It leads on the camera too: it builds the part when it has what it needs,
                // and otherwise opens the typing page, which says what's missing.
                CameraTopButton(title: "Make It", prominent: session.partPlan.isReady) { makeIt() }
                    .disabled((session.isEmpty && session.partShape == nil) || isMaking)
            } else {
                CameraTopButton(title: "Save") { save() }
                    .disabled(session.isEmpty || isSaving)
            }
        }
    }

    /// One line under the top row: what just happened, else what the camera needs, else what
    /// to do next (the coaching a first capture needs).
    @ViewBuilder private var hint: some View {
        if let notice, !isMeasuring {
            Pill(text: notice.text, systemImage: notice.systemImage, tint: .green)
                .transition(.opacity.combined(with: .scale(scale: 0.9)))
                .id(notice.id)
        } else {
            HintPill(conditions: camera?.conditions ?? CaptureConditions(photoCount: session.record.photos.count),
                     backend: cameraIsLive ? camera?.backend : nil,
                     measuring: isMeasuring ? (measuringNote ?? (firstPoint == nil ? "Aim at one end and tap +" : "Now the other end")) : nil,
                     coaching: cameraIsLive ? coaching : nil)
        }
    }

    /// The next step for this goal, from what the capture has so far.
    private var coaching: LocalizedStringKey? {
        switch session.goal {
        case .part:
            if session.record.dimensions.isEmpty {
                return arCamera != nil ? "Make a part that fits: point at the object, then tap Use" : "Make a part that fits: tap Measure or Type a number"
            }
            return session.partPlan.isReady ? "Ready: tap Make It" : "Next: tap Make It to choose what to make"
        case .scan:
            let count = session.record.photos.count
            if count == 0 { return "Copy an object in 3D: take photos all the way round" }
            return nil
        }
    }

    private func show(_ text: Text, systemImage: String) {
        let next = CameraNotice(text: text, systemImage: systemImage)
        withAnimation(.snappy) { notice = next }
        Task {
            try? await Task.sleep(for: .seconds(2.5))
            if notice?.id == next.id { withAnimation { notice = nil } }
        }
    }

    /// Above the capture bar: Scan's photo count with *Make a Model*, the prompts while
    /// typing, the describe field, and Part · Scan.
    @ViewBuilder private var bottomRows: some View {
        lensRow
        scanStatus
        if describing { promptChips }
        DescribeBar(session: session, focus: $describing, onOpen: openPanel)
            .frame(maxWidth: 560)
        if !describing {
            GoalSwitcher(goal: $session.goal)
        }
    }

    /// While typing: the dimensions that matter as chips; a tap adds that one.
    @ViewBuilder private var promptChips: some View {
        let prompts = session.prompts
        if !prompts.isEmpty {
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(prompts) { prompt in
                        Button(prompt.question) { entry = .typed(prompt) }
                            .buttonStyle(.glass)
                            .controlSize(.small)
                    }
                }
            }
            .scrollIndicators(.hidden)
            .frame(maxWidth: 560)
            .accessibilityLabel("Dimensions to add")
        }
    }

    /// Scan's lens choice and *Macro* badge (AVFoundation only).
    @ViewBuilder private var lensRow: some View {
        if let photoControls, !describing {
            LensRow(controls: photoControls)
        }
    }

    /// Scan's line: how many photos and whether that's enough, with *Make a Model* once it is.
    @ViewBuilder private var scanStatus: some View {
        if session.goal == .scan, !session.record.photos.isEmpty || session.record.objectCaptureImages != nil || session.photosBeingAdded > 0 {
            HStack(spacing: 8) {
                Label {
                    if session.record.objectCaptureImages != nil {
                        Text("Object Capture images saved")
                    } else {
                        PhotoCountLine.short(session.record.photos.count)
                    }
                } icon: {
                    Image(systemName: session.scanSource == nil ? "photo.on.rectangle" : "checkmark.circle.fill")
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.white)
                .padding(.leading, 12)
                if session.scanSource != nil {
                    Button("Make a Model") { makeModel() }
                        .buttonStyle(.glassProminent)
                        .controlSize(.small)
                }
            }
            .padding(.vertical, 4)
            .padding(.trailing, 4)
            .glassEffect(.regular, in: .capsule)
        }
    }

    private func details(inColumn: Bool) -> some View {
        CaptureDetails(session: session, inColumn: inColumn, onDone: closePanel) {
            GoalSection(session: session,
                        onQuestions: { showsChat = true },
                        onMakeModel: session.scanSource == nil ? nil : { makeModel() },
                        onAddFromPhotos: { showsPhotoPicker = true },
                        onAddFromFiles: { showsPhotoFiles = true },
                        supportsObjectCapture: LiveCamera.supportsObjectCapture)
        } trailing: {
            AIAssistanceSection(assistance: $session.aiAssistance, tier: session.tier)
        }
    }

    /// Shows the panel in one presentation only: the column when `compact` is false, the
    /// sheet when it's true. Full screen hides both.
    private func panelBinding(compact: Bool) -> Binding<Bool> {
        Binding(get: { showsDetails && !isFullScreen && (horizontalSizeClass == .compact) == compact },
                set: { shown in
                    // Only the presentation in use may close the panel; the other one is
                    // never shown and mustn't hide it.
                    if shown || (horizontalSizeClass == .compact) == compact { showsDetails = shown }
                })
    }

    private func openPanel() {
        describing = false
        detailsChosen = true
        showsDetails = true
    }

    private func closePanel() {
        detailsChosen = true
        showsDetails = false
    }

    private func enterFullScreen() {
        describing = false
        withAnimation(.snappy) { isFullScreen = true }
    }

    private func leaveFullScreen() {
        withAnimation(.snappy) { isFullScreen = false }
    }

    /// AI on, a model ready, and something to go on.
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

    /// Two tools each side of the shutter, as the camera page had before the two goals
    /// (forge-ios#175). Part: *Import* · *Measure* · shutter · *Type a number* · *Questions*.
    /// Scan: *Import* · *Measure* · shutter · *Photos* · *Walk around*. While measuring, only
    /// the shutter (**+**). On a phone on its side the tools drop their names.
    private func captureBar(vertical: Bool) -> some View {
        let layout = vertical ? AnyLayout(VStackLayout(alignment: .trailing, spacing: 6)) : AnyLayout(HStackLayout(spacing: 0))
        return layout {
            if isMeasuring {
                if vertical { Spacer(minLength: 0) }
                shutter(size: vertical ? 64 : 72)
                if vertical { Spacer(minLength: 0) }
            } else if vertical {
                // On its side the bar reads top to bottom, the goal's tools above the shutter,
                // each centred over it.
                Spacer(minLength: 0)
                GoalSwitcher(goal: $session.goal)
                goalTools(named: false).frame(width: 64)
                shutter(size: 64)
                measureTool(named: false).frame(width: 64)
                importTool(named: false).frame(width: 64)
                Spacer(minLength: 0)
            } else {
                importTool(named: true).frame(maxWidth: .infinity)
                measureTool(named: true).frame(maxWidth: .infinity)
                shutter(size: 72).padding(.horizontal, 4)
                goalTools(named: true)
            }
        }
        .frame(maxWidth: vertical ? nil : 520)
    }

    private func shutter(size: CGFloat) -> some View {
        ShutterButton(isMeasuring: isMeasuring, size: size) {
            if isMeasuring { addPointInTheMiddle() } else { takePhoto() }
        }
        .disabled(!cameraIsLive)
        .opacity(cameraIsLive ? 1 : 0.35)
    }

    /// The shutter's **+**: a point under the reticle. Camera Control's click does the same.
    private func addPointInTheMiddle() {
        addPoint(at: CGPoint(x: previewSize.width / 2, y: previewSize.height / 2))
    }

    /// Something over the camera that a click mustn't reach through.
    private var cameraIsCovered: Bool {
        entry != nil || showsChat || showsSuggestion || objectCapture != nil || scanModel != nil
            || localModelPrompt != nil || describing || panelIsSheet || showsPhotoPicker || showsPhotoFiles
            || savedProject != nil || errorMessage != nil
    }

    /// A model file, an empty plate or the test cube: Import opens Files, and holding it
    /// offers the rest, as the typing page's ＋ does.
    private func importTool(named: Bool) -> some View {
        Menu {
            Button("Import a File", systemImage: "square.and.arrow.down") { importFile() }
            Button("New Plate", systemImage: "square.dashed") {
                openWorkspace.empty(title: String(localized: "New plate"))
            }
            Button("Test Cube", systemImage: "cube") {
                openWorkspace.empty(title: String(localized: "New plate"), testCube: true)
            }
        } label: {
            SideButtonLabel(title: "Import", systemImage: "square.and.arrow.down", showsTitle: named)
        } primaryAction: {
            importFile()
        }
        .accessibilityLabel("Import a model")
        .accessibilityHint("STL, 3MF or OBJ from Files. Hold for a new plate or the test cube.")
    }

    /// Measuring with LiDAR, for both goals: a part's sizes, or a scan's real size.
    private func measureTool(named: Bool) -> some View {
        Button { toggleMeasuring() } label: {
            SideButtonLabel(title: "Measure", systemImage: "ruler", showsTitle: named)
        }
        .buttonStyle(.plain)
        .accessibilityHint(camera?.canMeasure == true ? "Place two points on the camera view" : "Type a measurement")
    }

    /// The goal's own two tools, after the shutter.
    @ViewBuilder private func goalTools(named: Bool) -> some View {
        let width: CGFloat? = named ? .infinity : nil
        switch session.goal {
        case .part:
            Button { entry = .typed(nil) } label: {
                SideButtonLabel(title: "Type a number", systemImage: "number", showsTitle: named)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Type a number")
            .frame(maxWidth: width)
            Button { showsChat = true } label: {
                SideButtonLabel(title: "Questions", systemImage: "bubble.left.and.text.bubble.right", showsTitle: named)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Answer a few questions")
            .frame(maxWidth: width)
        case .scan:
            Menu {
                Button("From Photos", systemImage: "photo.on.rectangle") { showsPhotoPicker = true }
                Button("From Files", systemImage: "folder") { showsPhotoFiles = true }
            } label: {
                SideButtonLabel(title: "Photos", systemImage: "photo.on.rectangle", showsTitle: named,
                                thumbnail: session.photoURLs.last)
            } primaryAction: {
                showsPhotoPicker = true
            }
            .accessibilityLabel("Add photos")
            .accessibilityHint("From Photos. Hold for Files.")
            .frame(maxWidth: width)
            Group {
                if LiveCamera.supportsObjectCapture {
                    Button { startObjectCapture() } label: {
                        SideButtonLabel(title: "Walk around", systemImage: "rotate.3d", showsTitle: named)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Walk around it with Object Capture")
                    .disabled(session.record.objectCaptureImages != nil)
                } else {
                    Color.clear.frame(width: 44, height: 44).accessibilityHidden(true)
                }
            }
            .frame(maxWidth: width)
        }
    }

    // MARK: Actions

    private func importFile() {
        openWorkspace.empty(title: String(localized: "New plate"), importing: true)
    }

    /// Switching goal stops measuring and moves the camera to the goal's engine (on a LiDAR
    /// device Part runs ARKit and Scan AVFoundation): a short fade to black hides the swap,
    /// about half a second (create-camera plan, device check D6).
    private func goalChanged() {
        stopMeasuring(restoringEngine: false)
        focusMark = nil
        guard let camera else { return }
        let goal = CameraGoal(session.goal)
        switchEngine(fading: CameraEngineKind.for(goal: goal, hardware: camera.hardware) != camera.engine) {
            await camera.setGoal(goal)
        }
    }

    /// Runs an engine change, behind a short fade to black when the engine really changes.
    private func switchEngine(fading: Bool, _ change: @escaping @MainActor () async -> Void) {
        Task {
            if fading { withAnimation(.easeIn(duration: 0.12)) { switchingEngine = true } }
            await change()
            if fading { withAnimation(.easeOut(duration: 0.25)) { switchingEngine = false } }
        }
    }

    /// Measuring needs ARKit's depth and tracking: in Scan on a LiDAR device the camera fades
    /// over to Part's engine while measuring and back after (decided 2026-12-13, create-camera
    /// plan); without LiDAR, Measure types a number.
    private func toggleMeasuring() {
        if isMeasuring {
            stopMeasuring()
            return
        }
        guard let camera, cameraIsLive, camera.engine(measuring: true) == .arKit else {
            entry = .typed(nil, noLiDAR: camera?.hardware.hasLiDAR != true)
            return
        }
        describing = false
        focusMark = nil
        isMeasuring = true
        firstPoint = nil
        measuringNote = nil
        camera.clearMarkers()
        switchEngine(fading: camera.engine != .arKit) { await camera.setMeasuring(true) }
    }

    /// Ends measuring; `restoringEngine` gives Scan its own camera back (a goal change brings
    /// the next goal's instead).
    private func stopMeasuring(restoringEngine: Bool = true) {
        isMeasuring = false
        firstPoint = nil
        measuringNote = nil
        camera?.clearMarkers()
        session.forgetLastMeasurement()
        guard restoringEngine, let camera, camera.isMeasuring else { return }
        switchEngine(fading: camera.engine(measuring: false) != camera.engine) { await camera.setMeasuring(false) }
    }

    /// Takes back the first point, else the last measurement.
    private func undoMeasuring() {
        measuringNote = nil
        if firstPoint != nil {
            firstPoint = nil
            camera?.clearMarkers()
        } else {
            session.undoLastMeasurement()
        }
    }

    private func addPoint(at point: CGPoint) {
        guard let camera, let depth = camera.depthPoint(at: point) else {
            measuringNote = "No depth there. Try a closer spot"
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

    /// *Use*: the three sizes join the capture, and the line under the top row says so, with
    /// which ones were too rough to count (forge-ios#227).
    private func used(_ size: ObjectSize) {
        session.use(size)
        let rough = [size.widthMM, size.depthMM, size.heightMM].count {
            Measuring.isTooUncertain(valueMM: $0, toleranceMM: size.toleranceMM)
        }
        if rough == 0 {
            show(Text("Added width, depth and height"), systemImage: "checkmark.circle.fill")
        } else {
            show(Text("Added 3 sizes · ^[\(rough) too rough](inflect: true): measure by hand"), systemImage: "checkmark.circle.fill")
        }
    }

    private func takePhoto() {
        guard let camera else { return }
        withAnimation(.easeOut(duration: 0.08)) { flash = true }
        Task {
            try? await Task.sleep(for: .milliseconds(120))
            withAnimation(.easeIn(duration: 0.25)) { flash = false }
        }
        Task {
            do {
                try session.addPhoto(try await camera.takePhotoWithDepth())
                session.photoTakenForPrompt()
                let count = session.record.photos.count
                show(session.goal == .scan ? Text("^[\(count) photo](inflect: true) of 20") : Text("Photo \(count) kept with this part"),
                     systemImage: "photo.fill")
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
        /// Make a model from the capture; `build` when the review's Make a Model was chosen.
        case makeModel(build: Bool)
        case walkAround
        /// Back to the camera on Scan to add photos: taken, or from Photos or Files.
        case addPhotos(ScanReview.PhotoSource)
    }

    private func coverDismissed() {
        let next = afterCover
        afterCover = nil
        switch next {
        case .makeModel(let build):
            makeModel(build: build)
        case .addPhotos(let source):
            session.goal = .scan
            Task { await camera?.start() }
            switch source {
            case .camera: break
            case .library: showsPhotoPicker = true
            case .files: showsPhotoFiles = true
            }
        case .walkAround:
            objectCaptureOnly = true
            startObjectCapture()
        case nil:
            Task { await camera?.start() }
        }
    }

    /// Opens Make a model on what the capture has: Object Capture's images or enough photos.
    /// It starts at the review, or builds straight away when the walk-around's review already
    /// chose Make a Model.
    private func makeModel(build: Bool = false) {
        let onlyObjectCapture = objectCaptureOnly && session.record.objectCaptureImages != nil
        objectCaptureOnly = false
        guard let source = onlyObjectCapture ? .objectCapture : session.scanSource else {
            Task { await camera?.start() }
            return
        }
        camera?.stop()
        let scan = ScanModelSession(capture: session, source: source)
        if build, Reconstruction.isSupported { scan.reconstruct() }
        scanModel = scan
    }

    /// *Make It*: Scan's model from its photos, or the part built from its shape and sizes,
    /// saved and opened on the plate. A part that isn't ready yet opens the typing page, which
    /// says what it still needs.
    private func makeIt() {
        guard session.goal == .part else {
            makeModel()
            return
        }
        let plan = session.partPlan
        guard plan.isReady else {
            if page == .camera { switchTo(.typing) }
            return
        }
        isMaking = true
        let location = ProjectsStore.shared.saveLocation
        Task {
            defer { isMaking = false }
            do {
                let made = try await GeneratorMaker.make(plan, from: session, to: location,
                                                         context: CreateFlow.generatorContext(for: PrinterLibrary.shared.selected))
                open(made.saved, objects: made.objects)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    /// The scan was saved as a project with its model in `vN/`: start a fresh capture and put
    /// the model on the plate, slicing into that folder.
    private func useScannedModel(_ saved: ScanModelSession.Saved) {
        scanModel = nil
        savedProject = saved.project.lastPathComponent
        open(saved)
    }

    /// A made model is saved: a fresh capture starts and the model opens on the plate, which
    /// slices into its project.
    private func open(_ saved: ScanModelSession.Saved, objects: [ImportedObject]? = nil) {
        session = CaptureSession()
        camera?.resetCapture()
        stopMeasuring()
        do {
            let objects = try objects ?? MeshImport.read(contentsOf: saved.model)
            openWorkspace.with(objects, title: saved.project.lastPathComponent,
                               destination: SliceDestination(location: saved.location, modelFile: saved.model))
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func save() {
        guard !session.isEmpty, !isSaving else { return }
        isSaving = true
        let location = ProjectsStore.shared.saveLocation
        Task {
            defer { isSaving = false }
            do {
                let project = try await session.save(to: location)
                savedProject = project.lastPathComponent
                session = CaptureSession()
                camera?.resetCapture()
                stopMeasuring()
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
/// Over the typing page they follow the system appearance like the page.
private struct SolidSheet: ViewModifier {
    var dark: Bool
    var background = Color(uiColor: .systemGroupedBackground)

    func body(content: Content) -> some View {
        if dark {
            content
                .environment(\.colorScheme, .dark)
                .presentationBackground(background)
        } else {
            content.presentationBackground(background)
        }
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


/// Something that just happened over the camera, said once.
struct CameraNotice: Equatable {
    let id = UUID()
    let text: Text
    let systemImage: String

    static func == (a: CameraNotice, b: CameraNotice) -> Bool { a.id == b.id }
}
