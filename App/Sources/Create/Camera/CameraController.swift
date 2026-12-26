// SPDX-License-Identifier: AGPL-3.0-only
import CaptureKit
import ForgeUI
import Observation
import PhotosUI
import ProjectFormat
import SwiftUI

/// What the camera cover does, apart from how it looks: the live camera's lifetime, the engine
/// that follows the goal (behind a short fade), measuring, focus, photos, the depth overlay,
/// what's said over the camera, and which panel and sheet are up. Moved from `CreateView`
/// without a change in behavior; the cover draws from it.
@MainActor @Observable
final class CameraController {
    /// The draft the camera adds to. Saving or making it swaps in a fresh one.
    var session: CaptureSession {
        didSet {
            guard session !== oldValue else { return }
            camera?.resetCapture()
            stopMeasuring()
        }
    }
    private(set) var camera: LiveCamera?
    /// False in previews and tests, which show the kit's placeholder.
    let drawsCamera: Bool
    /// Scan's lenses without a camera, for previews.
    @ObservationIgnored private let previewPhotoControls: PhotoControls?

    // Over the camera
    var isFullScreen = false
    private(set) var isMeasuring = false
    private(set) var firstPoint: DepthPoint?
    private(set) var measuringFoundNoDepth = false
    var focusMark: FocusMark?
    /// Black over the camera while it changes engine, hiding the swap.
    private(set) var switchingEngine = false
    /// The white flash as a photo is taken.
    private(set) var flash = false
    /// What just happened, said in place of the hint for a moment.
    private(set) var notice: (value: CameraCoaching.Notice, id: UUID)?
    /// Typing in the describe field; set by the view, which owns the focus.
    var describing = false
    var previewSize: CGSize = .zero

    // The panel: a column on regular widths, a sheet on compact ones.
    private(set) var showsPanel: Bool
    /// The panel was opened or closed by the person, so the layout no longer decides.
    @ObservationIgnored private var panelChosen: Bool
    var isCompactWidth = true
    /// The panel opens at its photos (from the last capture).
    var panelShowsPhotos = false

    // Sheets
    var entry: DimensionEntry?
    var showsGuideMe = false
    var showsPhotoPicker = false
    var showsPhotoFiles = false
    var errorMessage: String?
    /// The alert for `errorMessage`.
    var showsError: Bool {
        get { errorMessage != nil }
        set { if !newValue { errorMessage = nil } }
    }
    /// A scan cover (Object Capture, Build Model) is up: the camera stops under it.
    var isUnderScanCover = false

    init(session: CaptureSession, camera: LiveCamera? = nil, drawsCamera: Bool = true, showsPanel: Bool? = nil,
         fullScreen: Bool = false, measuring: Bool = false, photoControls: PhotoControls? = nil, focusMark: FocusMark? = nil) {
        self.session = session
        self.camera = camera
        self.drawsCamera = drawsCamera
        self.showsPanel = showsPanel ?? false
        panelChosen = showsPanel != nil
        isFullScreen = fullScreen
        isMeasuring = measuring
        previewPhotoControls = photoControls
        self.focusMark = focusMark
    }

    // MARK: Running

    /// Starts the camera, making it on first use. Nothing in previews.
    func start() async {
        guard drawsCamera, !isUnderScanCover else { return }
        if camera == nil { camera = LiveCamera(goal: CameraGoal(session.goal)) }
        await camera?.start()
    }

    func stop() {
        camera?.stop()
    }

    var isLive: Bool { camera?.isRunning == true }
    var canMeasure: Bool { camera?.canMeasure == true && isLive }
    /// Part's ARKit camera, which draws the mesh and finds the object in focus.
    var arCamera: ARCamera? { camera?.currentEngine as? ARCamera }
    /// Scan's lens state, from the running engine or the preview's.
    var photoControls: PhotoControls? {
        session.goal == .scan ? (camera?.photoControls ?? previewPhotoControls) : nil
    }

    /// Why there's no picture.
    var unavailableReason: CameraUnavailableView.Reason? {
        guard drawsCamera else { return nil }
        guard let camera else { return .starting }
        if camera.backend == .unavailable { return .noCamera }
        if camera.access == .denied { return .denied }
        return camera.access == .granted ? nil : .starting
    }

    /// The one hint over the camera.
    var coaching: CameraCoaching {
        CameraCoaching(notice: notice?.value,
                       measuring: isMeasuring ? (measuringFoundNoDepth ? .noDepth : firstPoint == nil ? .firstPoint : .secondPoint) : nil,
                       conditions: camera?.conditions ?? CaptureConditions(photoCount: session.record.photos.count),
                       isLive: isLive, readsDistance: camera?.backend == .lidar, goal: session.goal,
                       hasDimensions: !session.record.dimensions.isEmpty, partIsReady: session.partPlan.isReady,
                       findsObjects: arCamera != nil, photoCount: session.record.photos.count)
    }

    // MARK: The panel

    /// The panel as an inspector column (regular widths). Full screen hides it.
    var panelColumn: Bool {
        get { showsPanel && !isFullScreen && !isCompactWidth }
        set { if newValue || !isCompactWidth { setPanel(newValue) } }
    }

    /// The panel as a sheet (compact widths), kept plain because the inspector's own sheet
    /// wouldn't open again after a swipe (forge-ios#122).
    var panelSheet: Bool {
        get { showsPanel && !isFullScreen && isCompactWidth }
        set { if newValue || isCompactWidth { setPanel(newValue) } }
    }

    func setPanel(_ shown: Bool) {
        if shown { describing = false }
        panelChosen = true
        showsPanel = shown
    }

    /// Open by default only where the panel is a column beside the camera: expanded and large
    /// windows with a regular size class.
    func layoutChanged(_ layout: WorkspaceLayout, compactWidth: Bool) {
        isCompactWidth = compactWidth
        guard !panelChosen else { return }
        showsPanel = (layout == .expanded || layout == .large) && !compactWidth
    }

    /// Sheets go on the panel's sheet while it's up, else on the camera: a view can't present a
    /// second sheet over its first.
    var entryOnCamera: DimensionEntry? {
        get { panelSheet ? nil : entry }
        set { entry = newValue }
    }

    var entryOnPanel: DimensionEntry? {
        get { panelSheet ? entry : nil }
        set { entry = newValue }
    }

    var guideMeOnCamera: Bool {
        get { !panelSheet && showsGuideMe }
        set { showsGuideMe = newValue }
    }

    var guideMeOnPanel: Bool {
        get { panelSheet && showsGuideMe }
        set { showsGuideMe = newValue }
    }

    var photoPickerOnCamera: Bool {
        get { !panelSheet && showsPhotoPicker }
        set { showsPhotoPicker = newValue }
    }

    var photoPickerOnPanel: Bool {
        get { panelSheet && showsPhotoPicker }
        set { showsPhotoPicker = newValue }
    }

    var photoFilesOnCamera: Bool {
        get { !panelSheet && showsPhotoFiles }
        set { showsPhotoFiles = newValue }
    }

    var photoFilesOnPanel: Bool {
        get { panelSheet && showsPhotoFiles }
        set { showsPhotoFiles = newValue }
    }

    /// Something over the camera that a click mustn't reach through.
    func isCovered(byAlert alert: Bool) -> Bool {
        entry != nil || showsGuideMe || isUnderScanCover || describing || panelSheet || showsPhotoPicker || showsPhotoFiles
            || errorMessage != nil || alert
    }

    // MARK: Full screen

    func enterFullScreen() {
        describing = false
        withAnimation(.snappy) { isFullScreen = true }
    }

    func leaveFullScreen() {
        withAnimation(.snappy) { isFullScreen = false }
    }

    // MARK: Goal and engine

    /// Switching goal stops measuring and moves the camera to the goal's engine (on a LiDAR
    /// device Part runs ARKit and Scan AVFoundation): a short fade to black hides the swap.
    func goalChanged() {
        stopMeasuring(restoringEngine: false)
        focusMark = nil
        guard let camera else { return }
        let goal = CameraGoal(session.goal)
        switchEngine(fading: CameraEngineKind.for(goal: goal, hardware: camera.hardware) != camera.engine) {
            await camera.setGoal(goal)
        }
    }

    private func switchEngine(fading: Bool, _ change: @escaping @MainActor () async -> Void) {
        Task {
            if fading { withAnimation(.easeIn(duration: 0.12)) { switchingEngine = true } }
            await change()
            if fading { withAnimation(.easeOut(duration: 0.25)) { switchingEngine = false } }
        }
    }

    /// Off while measuring and in Scan; the mesh also goes in full screen when frames drop.
    func updateDepthOverlay() {
        arCamera?.showsDepthOverlay = session.goal == .part && !isMeasuring
        arCamera?.isFullScreen = isFullScreen
    }

    // MARK: Measuring

    /// Measuring needs ARKit's depth: in Scan on a LiDAR device the camera fades over to Part's
    /// engine while measuring and back after; without LiDAR, Measure opens Enter a Size and
    /// says why.
    func toggleMeasuring() {
        if isMeasuring {
            stopMeasuring()
            return
        }
        guard let camera, isLive, camera.engine(measuring: true) == .arKit else {
            entry = .typed(nil, noLiDAR: camera?.hardware.hasLiDAR != true)
            return
        }
        describing = false
        focusMark = nil
        isMeasuring = true
        firstPoint = nil
        measuringFoundNoDepth = false
        camera.clearMarkers()
        switchEngine(fading: camera.engine != .arKit) { await camera.setMeasuring(true) }
    }

    /// Ends measuring; `restoringEngine` gives Scan its own camera back (a goal change brings
    /// the next goal's instead).
    func stopMeasuring(restoringEngine: Bool = true) {
        isMeasuring = false
        firstPoint = nil
        measuringFoundNoDepth = false
        camera?.clearMarkers()
        session.forgetLastMeasurement()
        guard restoringEngine, let camera, camera.isMeasuring else { return }
        switchEngine(fading: camera.engine(measuring: false) != camera.engine) { await camera.setMeasuring(false) }
    }

    /// Measure as the tray's toggle: on starts measuring (or opens Enter a Size without
    /// LiDAR), off ends it.
    var measuringToggle: Bool {
        get { isMeasuring }
        set { if newValue != isMeasuring { toggleMeasuring() } }
    }

    /// Undo takes back the first point, else the last measurement.
    var canUndoMeasuring: Bool { firstPoint != nil || session.lastMeasurement != nil }

    func undoMeasuring() {
        measuringFoundNoDepth = false
        if firstPoint != nil {
            firstPoint = nil
            camera?.clearMarkers()
        } else {
            session.undoLastMeasurement()
        }
    }

    /// The shutter's **+**: a point under the reticle. Camera Control's click does the same.
    func addPointInTheMiddle() {
        addPoint(at: CGPoint(x: previewSize.width / 2, y: previewSize.height / 2))
    }

    func addPoint(at point: CGPoint) {
        guard let camera, let depth = camera.depthPoint(at: point) else {
            measuringFoundNoDepth = true
            return
        }
        measuringFoundNoDepth = false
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

    // MARK: Touches on the camera

    /// A tap: leaves full screen, places a point while measuring, else brings the object there
    /// into focus (Part) and focuses the lens where the engine can.
    func tapped(at point: CGPoint) {
        if isFullScreen {
            leaveFullScreen()
        } else if isMeasuring {
            addPoint(at: point)
        } else {
            if let arCamera, session.goal == .part { arCamera.focusObject(at: point) }
            focus(at: point, lock: false)
        }
    }

    /// A long press locks focus and exposure there for a series.
    func pressed(at point: CGPoint) {
        if !isFullScreen && !isMeasuring { focus(at: point, lock: true) }
    }

    /// Focuses where tapped; a tap after a lock lets focus and exposure follow the scene again.
    private func focus(at point: CGPoint, lock: Bool) {
        guard let camera else { return }
        if !lock, focusMark?.locked == true { camera.unlockFocus() }
        guard camera.focus(at: point, lock: lock) else { return }
        let mark = FocusMark(point: point, locked: lock)
        withAnimation(.easeOut(duration: 0.15)) { focusMark = mark }
        guard !lock else { return }
        Task {
            try? await Task.sleep(for: .seconds(1.5))
            if focusMark?.id == mark.id { withAnimation { focusMark = nil } }
        }
    }

    // MARK: Use, photos

    /// Use: the three sizes join the draft, and the hint says so, with how many were too rough.
    func used(_ size: ObjectSize) {
        session.use(size)
        let rough = [size.widthMM, size.depthMM, size.heightMM].count {
            Measuring.isTooUncertain(valueMM: $0, toleranceMM: size.toleranceMM)
        }
        show(.sizesAdded(rough: rough))
    }

    func takePhoto() {
        guard let camera else { return }
        withAnimation(.easeOut(duration: 0.08)) { flash = true }
        Task {
            try? await Task.sleep(for: .milliseconds(120))
            withAnimation(.easeIn(duration: 0.25)) { flash = false }
        }
        // The camera can be on another draft by the time the photo comes.
        let session = session
        session.photosBeingTaken += 1
        Task {
            defer { session.photosBeingTaken -= 1 }
            do {
                try session.addPhoto(try await camera.takePhotoWithDepth())
                session.photoTakenForPrompt()
                show(.photoKept(count: session.record.photos.count, goal: session.goal))
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    /// The shutter: a photo, or a point while measuring.
    func shutter() {
        if isMeasuring { addPointInTheMiddle() } else { takePhoto() }
    }

    func show(_ value: CameraCoaching.Notice) {
        let next = (value: value, id: UUID())
        withAnimation(.snappy) { notice = next }
        Task {
            try? await Task.sleep(for: .seconds(2.5))
            if notice?.id == next.id { withAnimation { notice = nil } }
        }
    }

    /// Photos picked from the library join the draft's photos.
    func importPhotos(_ items: [PhotosPickerItem]) {
        guard !items.isEmpty else { return }
        let session = session
        Task {
            let failures = await session.importPhotos(count: items.count) { index in
                try await items[index].loadTransferable(type: Data.self)
            }
            reportImport(failures)
        }
    }

    /// Photos from Files (any image type) join the same way.
    func importPhotoFiles(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        let session = session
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
            ? String(localized: "^[\(failures.count) photo](inflect: true) couldn’t be added. Check there’s free space on this device.",
                     table: "Create", comment: "Camera: photos couldn't be stored")
            : String(localized: "^[\(failures.count) photo](inflect: true) couldn’t be read as an image and wasn’t added.",
                     table: "Create", comment: "Camera: photos couldn't be read")
    }

    /// Photos for Scan, from the camera, Photos or Files: what Build Model's Add Photos asks.
    func addPhotos(from source: ScanReview.PhotoSource) {
        session.goal = .scan
        switch source {
        case .camera: break
        case .library: showsPhotoPicker = true
        case .files: showsPhotoFiles = true
        }
    }
}
