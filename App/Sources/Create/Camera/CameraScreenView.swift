// SPDX-License-Identifier: AGPL-3.0-only
import CaptureKit
import ForgeUI
import PhotosUI
import ProjectFormat
import SwiftUI

/// The camera, a full-screen cover over Create (`scene.capture`; forge D-45): the feed under
/// scrims at its top and bottom; the top bar with the X, the badges and the goal's action; one
/// line of coaching; over the feed Part's object box with Use, the focus mark, the reticle while
/// measuring; Scan's lenses and line; the describe field; the tray; and Camera's bottom row with
/// the last photo, Part · Scan and Type. Its panel is an inspector column on wide windows and a
/// sheet on narrow ones. It's dark whatever the appearance, on this cover only (forge-ios#103).
/// The camera runs only while the cover is up and nothing covers it (D-36).
struct CameraScreenView: View {
    @Environment(CreateFlow.self) private var flow
    @Environment(ProjectsStore.self) private var projects
    @Environment(\.openWorkspace) private var openWorkspace
    @Environment(\.workspaceLayout) private var layout
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.forgeMotion) private var motion
    @State private var controller: CameraController
    @State private var scan = ScanFlowState()
    @State private var pickedPhotos: [PhotosPickerItem] = []
    @State private var showsSaved = false
    /// Build Model asked for from the panel's sheet: it opens once the sheet has gone.
    @State private var buildAfterPanel: ScanModelSession?
    @FocusState private var describing: Bool
    /// Build Model's Add Photos from the home: the camera opens on Scan with Photos or Files.
    private let photosOnArrival: ScanReview.PhotoSource?

    /// - Parameters:
    ///   - camera: a camera to run instead of the device's (`FakeCameraEngine`, for previews).
    ///   - drawsCamera: false in previews and snapshots, which show the kit's placeholder.
    ///   - showsPanel, fullScreen, measuring, photoControls, focusMark: a state to start in,
    ///     for previews.
    init(session: CaptureSession, camera: LiveCamera? = nil, drawsCamera: Bool = true, showsPanel: Bool? = nil, fullScreen: Bool = false, measuring: Bool = false,
         photoControls: PhotoControls? = nil, focusMark: FocusMark? = nil, photosOnArrival: ScanReview.PhotoSource? = nil) {
        _controller = State(initialValue: CameraController(session: session, camera: camera, drawsCamera: drawsCamera, showsPanel: showsPanel,
                                                           fullScreen: fullScreen, measuring: measuring, photoControls: photoControls,
                                                           focusMark: focusMark))
        self.photosOnArrival = photosOnArrival
    }

    private var session: CaptureSession { controller.session }
    /// A phone on its side; from the size class, which the keyboard doesn't change (forge-ios#122).
    private var isCompactHeight: Bool { verticalSizeClass == .compact }
    private var isRegularWidth: Bool { horizontalSizeClass == .regular }

    var body: some View {
        NavigationStack {
            ScanFlowView(state: scan, session: session, building: $scan.building,
                         onUse: { flow.useScannedModel($0, with: openWorkspace) },
                         onAddPhotos: { source in
                             controller.addPhotos(from: source)
                             resumeAfterScanCover()
                         },
                         onIdle: resumeAfterScanCover) {
                screen
            }
            .toolbar(.hidden, for: .navigationBar)
            .inspector(isPresented: $controller.panelColumn) {
                panel(inColumn: true)
                    .inspectorColumnWidth(min: 300, ideal: 360, max: 440)
            }
        }
        .sheet(isPresented: $controller.panelSheet, onDismiss: {
            if let model = buildAfterPanel {
                buildAfterPanel = nil
                scan.building = model
            }
        }) {
            panel(inColumn: false)
                .presentationDetents([.medium, .large])
                .cameraSheet()
                .captureSheets(controller: controller, entry: $controller.entryOnPanel, guideMe: $controller.guideMeOnPanel)
                .photoImports(controller: controller, picker: $controller.photoPickerOnPanel, files: $controller.photoFilesOnPanel,
                              picked: $pickedPhotos)
        }
        .captureSheets(controller: controller, entry: $controller.entryOnCamera, guideMe: $controller.guideMeOnCamera)
        .photoImports(controller: controller, picker: $controller.photoPickerOnCamera, files: $controller.photoFilesOnCamera,
                      picked: $pickedPhotos)
        .onChange(of: pickedPhotos) { _, items in
            guard !items.isEmpty else { return }
            pickedPhotos = []
            controller.importPhotos(items)
        }
        .alert(Text("Couldn’t Save", tableName: "Create", comment: "Camera: something failed"),
               isPresented: $controller.showsError, presenting: controller.errorMessage) { _ in
            Button {} label: { Text("OK", tableName: "Create", comment: "Camera: closes the alert") }
        } message: { message in
            Text(verbatim: message)
        }
        .alert(Text("Saved to Library", tableName: "Create", comment: "Camera: the draft was saved"), isPresented: $showsSaved,
               presenting: flow.savedProject) { _ in
            Button {} label: { Text("OK", tableName: "Create", comment: "Camera: closes the alert") }
        } message: { project in
            Text("Saved as “\(project)”. The next capture starts fresh.", tableName: "Create", comment: "Camera: where the draft was saved")
        }
        .statusBarHidden(controller.isFullScreen)
        .hidesPrintBar()
        .sensoryFeedback(.success, trigger: controller.notice?.id) { _, new in new != nil }
        .cameraClicks(controller.camera, isMeasuring: controller.isMeasuring, isCovered: controller.isCovered(byAlert: showsSaved)) { action in
            switch action {
            case .addPoint: controller.addPointInTheMiddle()
            case .takePhoto: controller.takePhoto()
            case .ignore: break
            }
        }
        .captureSurface()
        .environment(\.colorScheme, .dark)
        .task {
            if let photosOnArrival { controller.addPhotos(from: photosOnArrival) }
            await controller.start()
        }
        .onDisappear { controller.stop() }
        .onChange(of: scenePhase) { _, phase in
            guard controller.drawsCamera, !scan.isCovering else { return }
            if phase == .active { Task { await controller.start() } } else { controller.stop() }
        }
        .onChange(of: scan.isCovering) { _, covering in
            controller.isUnderScanCover = covering
            if covering { controller.stop() }
        }
        .onChange(of: ObjectIdentifier(flow.session)) { _, _ in controller.session = flow.session }
        .onChange(of: session.goal) { _, _ in
            controller.goalChanged()
            CaptureGoal.changed.sendDonation()
        }
        .onChange(of: [session.goal == .part, controller.isMeasuring, controller.isFullScreen, controller.arCamera != nil], initial: true) {
            controller.updateDepthOverlay()
        }
        .onChange(of: PanelLayout(layout: layout, compactWidth: horizontalSizeClass == .compact), initial: true) { _, panel in
            controller.layoutChanged(panel.layout, compactWidth: panel.compactWidth)
        }
        .onChange(of: describing) { _, typing in controller.describing = typing }
        .onChange(of: controller.describing) { _, typing in if !typing { describing = false } }
        // Errors and saves from the flow show here while the cover is up, not on the home under it.
        .onChange(of: flow.errorMessage) { _, message in
            guard let message else { return }
            controller.errorMessage = message
            flow.errorMessage = nil
        }
        .onChange(of: flow.savedProject) { _, project in
            if project != nil, flow.camera != nil { showsSaved = true }
        }
        .onChange(of: showsSaved) { _, shown in if !shown { flow.savedProject = nil } }
    }

    // MARK: The screen

    private var screen: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            feed
                .swipesBetweenModes(canSwipeModes ? CaptureGoal.allCases : [session.goal],
                                    selection: Bindable(session).goal.animation(.snappy))
            if describing {
                // Typing: the camera dims, and a tap on it puts the keyboard away.
                Color.black.opacity(0.4)
                    .ignoresSafeArea()
                    .onTapGesture { describing = false }
                    .accessibilityHidden(true)
            }
            if !controller.isFullScreen { scrims }
            // Camera chrome grows with the text up to the first accessibility size, then holds,
            // as Camera's does, so the feed stays in view; its glyph-only controls show their
            // names large on a long press.
            controls
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        }
    }

    private var canSwipeModes: Bool { !controller.isMeasuring && !controller.isFullScreen }

    /// The live preview once access is granted, fading in over the dark field (forge-ios#230);
    /// what's wrong when there's no picture; the kit's placeholder in previews.
    @ViewBuilder private var feed: some View {
        if !controller.drawsCamera {
            ForgeUI.CameraPlaceholder()
                .ignoresSafeArea()
                .contentShape(.rect)
                .onTapGesture { if controller.isFullScreen { controller.leaveFullScreen() } }
                .overlay { feedMarks }
        } else if let camera = controller.camera, controller.unavailableReason == nil {
            CameraPreview(camera: camera, onTap: { controller.tapped(at: $0) }, onLongPress: { controller.pressed(at: $0) })
                .background { CameraUnavailableView(reason: .starting) }
                .overlay { depthOverlay }
                .overlay { feedMarks }
                .overlay { Color.black.opacity(controller.switchingEngine ? 1 : 0).allowsHitTesting(false) }
                .overlay { Color.white.opacity(controller.flash ? 0.7 : 0).allowsHitTesting(false) }
                .onGeometryChange(for: CGSize.self) { $0.size } action: { controller.previewSize = $0 }
                .ignoresSafeArea()
                .accessibilityLabel(Text("Camera", tableName: "Create", comment: "Camera: the feed, spoken"))
                .accessibilityHint(controller.isMeasuring
                                   ? Text("Double-tap to place a measuring point", tableName: "Create", comment: "Camera: the feed's hint while measuring")
                                   : Text(verbatim: ""))
        } else {
            CameraUnavailableView(reason: controller.unavailableReason ?? .starting, isCompactHeight: isCompactHeight)
                .opacity(controller.isFullScreen ? 0.6 : 1)
                .contentShape(.rect)
                .onTapGesture { if controller.isFullScreen { controller.leaveFullScreen() } }
        }
    }

    /// The reticle while measuring and the focus mark where a tap focused.
    @ViewBuilder private var feedMarks: some View {
        if controller.isMeasuring {
            ForgeUI.Reticle(.target)
                .frame(width: 32, height: 32)
                .accessibilityHidden(true)
        } else if let mark = controller.focusMark {
            CaptureFocusMark(mark.locked ? .locked : .focusing,
                             label: Text("AE/AF Lock", tableName: "Create", comment: "Camera: focus and exposure are locked"))
                .frame(width: 76, height: 76)
                .position(mark.point)
                .ignoresSafeArea()
                .allowsHitTesting(false)
                .transition(.opacity)
                .accessibilityLabel(mark.locked
                                    ? Text("Focus and exposure locked", tableName: "Create", comment: "Camera: the focus mark, locked")
                                    : Text("Focused here", tableName: "Create", comment: "Camera: the focus mark"))
        }
    }

    /// Part's object in focus with its size and Use (ARKit only), off while measuring.
    @ViewBuilder private var depthOverlay: some View {
        if let arCamera = controller.arCamera, session.goal == .part, !controller.isMeasuring {
            ObjectInFocusLayer(tracker: arCamera.objectInFocus, showsUse: !controller.isFullScreen) { size in
                controller.used(size)
            }
        }
    }

    /// Camera's treatment: the top and bottom darkened under the words and the glass.
    private var scrims: some View {
        GeometryReader { proxy in
            VStack(spacing: 0) {
                MediaScrim(.top).frame(height: proxy.size.height / 5)
                Spacer(minLength: 0)
                MediaScrim(.bottom).frame(height: proxy.size.height / 3)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    // MARK: The control layer

    @ViewBuilder private var controls: some View {
        if controller.isFullScreen {
            CameraFullScreenView(controller: controller)
        } else if isCompactHeight {
            CameraSideLayoutView {
                topBar
            } describe: {
                if !controller.isMeasuring {
                    HStack(alignment: .top, spacing: Tokens.Spacing.s) {
                        describeField.frame(maxWidth: 440)
                        typeButton
                    }
                    if describing { promptChips }
                }
            } coaching: {
                coaching
            } aboveTray: {
                aboveTray
            } column: {
                if !describing {
                    VStack(spacing: Tokens.Spacing.m) {
                        CameraModeSwitchView(goal: Bindable(session).goal, iconsOnly: true)
                        tray(axis: .vertical)
                        lastCapture
                    }
                }
            }
            .ignoresSafeArea(.keyboard)
        } else {
            VStack(spacing: Tokens.Spacing.s) {
                topBar
                coaching
                Spacer(minLength: 0)
                aboveTray
                if !controller.isMeasuring {
                    if describing { promptChips }
                    describeField.frame(maxWidth: 560)
                }
                if !describing && !isRegularWidth {
                    tray(axis: .horizontal).frame(maxWidth: 520)
                    if !controller.isMeasuring { bottomRow.frame(maxWidth: 520) }
                }
            }
            .padding(.trailing, isRegularWidth ? 96 : 0)
            .overlay(alignment: .trailing) {
                if isRegularWidth && !describing { regularColumn }
            }
            .padding(.horizontal)
            .padding(.bottom, Tokens.Spacing.s)
            // Only typing over the camera moves the controls: the panel's fields leave them.
            .ignoresSafeArea(.keyboard, edges: describing ? [] : .bottom)
        }
    }

    private var topBar: some View {
        CameraTopBarView(controller: controller, session: session, isMaking: flow.isMaking, isSaving: flow.isSaving,
                         onClose: { flow.camera = nil },
                         onMakeIt: { Task { await flow.makeIt(to: projects.saveLocation, openWorkspace: openWorkspace) } },
                         onSaveDraft: { Task { await flow.save(to: projects.saveLocation) } })
    }

    @ViewBuilder private var coaching: some View {
        if let hint = controller.coaching.hint {
            CoachingCapsule(hint.text, systemImage: hint.systemImage, tone: hint.tone)
                .id(hint.id)
                .transition(motion.transition(AnyTransition(.blurReplace)))
                .accessibilityIdentifier("create.camera.coaching")
        }
    }

    /// Over the tray: the last measurement while measuring; Scan's lenses and its line.
    @ViewBuilder private var aboveTray: some View {
        if controller.isMeasuring {
            MeasuringReadoutView(session: session)
        } else if !describing {
            if let controls = controller.photoControls { LensPickerView(controls: controls) }
            scanLine
        }
    }

    /// Scan's line: how many photos and whether that's enough, with Build Model once it is.
    @ViewBuilder private var scanLine: some View {
        if session.goal == .scan,
           !session.record.photos.isEmpty || session.record.objectCaptureImages != nil || session.photosBeingAdded > 0 {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Tokens.Spacing.s) { scanLineParts }
                VStack(spacing: Tokens.Spacing.s) { scanLineParts }
            }
        }
    }

    @ViewBuilder private var scanLineParts: some View {
        InstructionCapsule(session.record.objectCaptureImages != nil
                           ? Text("Object Capture images saved", tableName: "Create", comment: "Camera: a walk-around was saved")
                           : PhotoCountLine.short(session.record.photos.count),
                           systemImage: session.scanSource == nil ? "photo.on.rectangle" : "checkmark.circle.fill")
        if session.scanSource != nil {
            Button(action: buildModel) { Text("Build Model", tableName: "Create", comment: "Camera: builds a model from the scan") }
                .prominentButton(.glass)
                .accessibilityIdentifier("create.camera.build-model")
        }
    }

    private var describeField: some View {
        DescribeBar(session: session, focus: $describing, onOpen: { controller.setPanel(true) })
            .accessibilityIdentifier("create.camera.describe")
    }

    /// While typing: the dimensions that matter as chips; a tap adds that one.
    @ViewBuilder private var promptChips: some View {
        let prompts = session.prompts
        if !prompts.isEmpty {
            ScrollView(.horizontal) {
                GlassEffectContainer(spacing: Tokens.Spacing.s) {
                    HStack(spacing: Tokens.Spacing.s) {
                        ForEach(prompts) { prompt in
                            Button { controller.entry = .typed(prompt) } label: { Text(verbatim: prompt.question) }
                                .buttonStyle(.glass)
                        }
                    }
                }
            }
            .scrollIndicators(.hidden)
            .frame(maxWidth: 560)
            .accessibilityLabel(Text("Dimensions to add", tableName: "Create", comment: "Camera: the prompt chips, spoken"))
        }
    }

    private var typeButton: some View {
        Button { flow.showTyping() } label: {
            Label { Text("Type", tableName: "Create", comment: "Camera: closes the camera for the typing page") } icon: {
                Image(systemName: "keyboard")
            }
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .controlSize(.large)
        .accessibilityHint(Text("Opens the typing page, keeping everything", tableName: "Create", comment: "Camera: Type's hint"))
        .accessibilityIdentifier("create.camera.type")
    }

    private func tray(axis: Axis) -> some View {
        CameraToolTrayView(controller: controller, session: session, axis: axis,
                           onImportModel: { flow.importModel(with: openWorkspace) },
                           onNewPlate: { flow.newPlate(with: openWorkspace) },
                           onTestCube: { flow.testCube(with: openWorkspace) },
                           onWalkAround: startObjectCapture)
    }

    private var bottomRow: some View {
        CameraBottomRowView(session: session, onLastCapture: showPhotos, onType: { flow.showTyping() })
    }

    private var lastCapture: some View {
        LastCaptureButton(Text("Photos", tableName: "Create", comment: "Camera: the draft's photos"), count: session.record.photos.count,
                          action: showPhotos) {
            CameraThumbnailView(url: session.photoURLs.last)
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .accessibilityShowsLargeContentViewer()
        .accessibilityIdentifier("create.camera.last-capture")
    }

    /// Regular widths: the scene's trailing column, the tray over the last photo, the mode
    /// switch and Type.
    private var regularColumn: some View {
        VStack(spacing: Tokens.Spacing.l) {
            tray(axis: .vertical).fixedSize(horizontal: false, vertical: true)
            if !controller.isMeasuring {
                CameraBottomRowView(session: session, axis: .vertical, onLastCapture: showPhotos, onType: { flow.showTyping() })
            }
        }
    }

    // MARK: The panel

    private func panel(inColumn: Bool) -> some View {
        CapturePanelView(controller: controller, session: session, inColumn: inColumn,
                         onBuildModel: session.goal == .scan && session.scanSource != nil ? { buildModel() } : nil)
    }

    private func showPhotos() {
        controller.panelShowsPhotos = true
        controller.setPanel(true)
    }

    // MARK: Scan

    private func buildModel() {
        guard let model = scan.model(for: session) else { return }
        if controller.panelSheet {
            buildAfterPanel = model
            controller.setPanel(false)
        } else {
            scan.building = model
        }
    }

    private func startObjectCapture() {
        scan.startObjectCapture(for: session)
    }

    /// A scan cover has gone: the camera comes back.
    private func resumeAfterScanCover() {
        controller.isUnderScanCover = false
        Task { await controller.start() }
    }
}

/// Whether the panel starts open: the window's layout and width class.
private struct PanelLayout: Equatable {
    let layout: WorkspaceLayout
    let compactWidth: Bool
}

private extension View {
    /// Sheets over the camera are dark like it, on an opaque background: a see-through sheet lets
    /// the camera and the controls under it show behind the words. The scheme goes in the
    /// environment, never `preferredColorScheme`, which darkened every tab (forge-ios#103).
    func cameraSheet(background: Color = Color(uiColor: .systemGroupedBackground)) -> some View {
        environment(\.colorScheme, .dark)
            .presentationBackground(background)
    }

    /// Photos and Files for a scan, from wherever is on top.
    func photoImports(controller: CameraController, picker: Binding<Bool>, files: Binding<Bool>,
                      picked: Binding<[PhotosPickerItem]>) -> some View {
        photosPicker(isPresented: picker, selection: picked, matching: .images, preferredItemEncoding: .current)
            .fileImporter(isPresented: files, allowedContentTypes: [.image], allowsMultipleSelection: true) { result in
                if case .success(let urls) = result { controller.importPhotoFiles(urls) }
            }
    }

    /// Naming or typing a measurement and Guide Me, from wherever is on top: the panel's sheet
    /// while it's up, the camera otherwise.
    func captureSheets(controller: CameraController, entry: Binding<DimensionEntry?>, guideMe: Binding<Bool>) -> some View {
        sheet(item: entry, onDismiss: { controller.camera?.clearMarkers() }) { entry in
            DimensionEntrySheet(session: controller.session, entry: entry)
                .presentationDetents([.medium, .large])
                .cameraSheet()
        }
        .sheet(isPresented: guideMe) {
            DescribeChat(session: controller.session)
                .presentationDetents([.medium, .large])
                .cameraSheet(background: Color(uiColor: .systemBackground))
        }
    }
}
