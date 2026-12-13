// SPDX-License-Identifier: MPL-2.0
#if os(iOS)
import AVFoundation
import UIKit

/// The AVFoundation engine: a capture session's preview and full-resolution photos. Create's
/// goal Scan uses it for photos, and every goal does on devices without LiDAR
/// (docs/plans/create-camera.md, E3, E4, E8):
/// - **Lenses:** the virtual triple (or dual-wide) camera switches lenses by itself, so it
///   moves to the ultra-wide close up (macro); the lens choice is `photoControls`.
/// - **Depth:** at 1× on a LiDAR phone it runs `builtInLiDARDepthCamera` instead, and every
///   HEIC carries its depth map, as Object Capture's images do; closer than the wide lens
///   focuses it hands over to the virtual camera for macro and comes back (`AutoMacro`).
/// - **Focus:** a tap focuses and exposes there; a long press locks both for a series.
/// - **Pressure:** the device's system pressure (heat, battery) goes out with the readings.
/// - Light from the camera's ISO.
@MainActor
public final class PhotoCamera: CameraEngine {
    public var kind: CameraEngineKind { .avFoundation }
    public var backend: CameraBackend { .camera }
    public var canMeasure: Bool { false }
    public var needsCameraAccess: Bool { true }
    public var onReading: (@MainActor (CameraReading) -> Void)?

    /// The lens choice, macro and focus-lock state.
    public let controls: PhotoControls
    public var photoControls: PhotoControls? { controls }

    /// Adds Camera Control's controls (E5) to the session. Called on the session's queue inside
    /// its configuration each time the capture device is chosen, after the previous controls
    /// are removed, so it only adds. By default the lens picker and the system zoom slider
    /// (`CaptureControls`); a new value replaces them.
    public var configureControls: (@Sendable (AVCaptureSession, AVCaptureDevice) -> Void)? {
        didSet { pipeline.configureControls = configureControls }
    }

    private let pipeline = VideoPipeline()
    /// Camera Control's lens picker and zoom slider; the picker selects through `controls`.
    private let cameraControls: CaptureControls
    private var lightTimer: Timer?
    private var reading = CameraReading()
    private var autoMacro = AutoMacro()
    /// The running camera's minimum focus distance, meters.
    private var minimumFocus: Float = 0.2
    private weak var preview: PreviewView?

    public init() {
        let controls = PhotoControls(lenses: [.wide])
        self.controls = controls
        let cameraControls = CaptureControls(onIndex: { [weak controls] index in
            guard let controls, controls.lenses.indices.contains(index) else { return }
            controls.select(controls.lenses[index])
        })
        self.cameraControls = cameraControls
        controls.onSelect = { [weak self] lens in self?.lensChosen(lens) }
        pipeline.configureControls = { session, device in cameraControls.install(on: session, device: device) }
        pipeline.events = PipelineEvents(
            macroActive: { [weak self] isUltraWide, time in self?.activeLensChanged(isUltraWide: isUltraWide, at: time) },
            pressure: { [weak self] pressure in self?.pressureChanged(pressure) },
            centerDepth: { [weak self] meters in self?.depthReading(meters) },
            setup: { [weak self] setup, isUltraWide, minimumFocus in
                self?.controls.carriesDepth = setup.depth
                self?.controls.isMacroActive = isUltraWide
                self?.minimumFocus = minimumFocus
            })
    }

    /// Whether this device has a back camera.
    public static var isSupported: Bool {
        #if targetEnvironment(simulator)
        false
        #else
        AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) != nil
        #endif
    }

    public func start() async {
        let pipeline = self.pipeline
        let lens = controls.selected
        let hardware = await Task.detached { pipeline.start(lens: lens) }.value
        controls.update(lenses: hardware.lenses)
        updateCameraControl()
        // The session's first device was set up before the lenses were known here.
        Task.detached { pipeline.reinstallControls() }
        reading = CameraReading()
        onReading?(reading)
        lightTimer?.invalidate()
        lightTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, let fraction = self.pipeline.isoFraction() else { return }
                self.reading.light = LightLevel(isoFraction: fraction)
                self.onReading?(self.reading)
            }
        }
    }

    public func stop() async {
        lightTimer?.invalidate()
        lightTimer = nil
        let pipeline = self.pipeline
        await Task.detached { pipeline.stop() }.value
    }

    public func makePreviewView() -> UIView {
        let view = pipeline.makePreviewView()
        preview = view
        return view
    }

    public func takePhoto() async throws -> EnginePhoto {
        EnginePhoto(data: try await pipeline.capturePhoto())
    }

    public func depthPoint(at viewPoint: CGPoint) -> DepthPoint? { nil }
    public func addMarker(at point: DepthPoint) {}
    public func clearMarkers() {}

    // MARK: Focus

    public func focus(at viewPoint: CGPoint, lock: Bool) -> Bool {
        guard let preview else { return false }
        let devicePoint = preview.previewLayer.captureDevicePointConverted(fromLayerPoint: viewPoint)
        guard (0...1).contains(devicePoint.x), (0...1).contains(devicePoint.y) else { return false }
        controls.focusLocked = lock
        let pipeline = self.pipeline
        Task.detached { pipeline.focus(at: devicePoint, lock: lock) }
        return true
    }

    public func unlockFocus() {
        guard controls.focusLocked else { return }
        controls.focusLocked = false
        let pipeline = self.pipeline
        Task.detached { pipeline.focus(at: CGPoint(x: 0.5, y: 0.5), lock: false) }
    }

    // MARK: Lenses

    private func lensChosen(_ lens: PhotoLens) {
        autoMacro.reset()
        controls.focusLocked = false
        apply(lens: lens, autoMacro: false)
        updateCameraControl()
    }

    /// Camera Control's lens picker shows the lenses on offer and the one chosen.
    private func updateCameraControl() {
        cameraControls.update(
            lensTitles: controls.lenses.map { CameraControlLens.title(isMacro: $0.kind == .macro, factor: $0.factor) },
            selected: controls.lenses.firstIndex(of: controls.selected) ?? 0)
    }

    private func apply(lens: PhotoLens, autoMacro: Bool) {
        let pipeline = self.pipeline
        Task.detached { pipeline.apply(lens: lens, autoMacro: autoMacro) }
    }

    private func depthReading(_ meters: Float?) {
        guard controls.selected == .wide, autoMacro.depthReading(meters: meters, minimumFocusDistance: minimumFocus) else { return }
        apply(lens: .wide, autoMacro: true)
    }

    private func activeLensChanged(isUltraWide: Bool, at time: TimeInterval) {
        controls.isMacroActive = isUltraWide
        if autoMacro.activeLens(isUltraWide: isUltraWide, at: time), controls.selected == .wide {
            apply(lens: .wide, autoMacro: false)
        }
    }

    private func pressureChanged(_ pressure: CameraPressure) {
        reading.pressure = pressure
        onReading?(reading)
    }
}

/// What the pipeline reports back, on the main actor.
private struct PipelineEvents: Sendable {
    /// The virtual camera's active lens is (or isn't) the ultra-wide, at a time in seconds.
    var macroActive: @MainActor @Sendable (Bool, TimeInterval) -> Void
    var pressure: @MainActor @Sendable (CameraPressure) -> Void
    /// LiDAR's depth in the middle of the view, meters.
    var centerDepth: @MainActor @Sendable (Float?) -> Void
    /// The session runs a new setup: whether the ultra-wide is active right away, and the
    /// camera's minimum focus distance in meters.
    var setup: @MainActor @Sendable (PhotoDeviceSetup, Bool, Float) -> Void
}

/// The camera without ARKit: a capture session, its preview layer, photo output, and (on the
/// LiDAR camera) a depth stream for macro. Every call into AVFoundation happens on `queue`,
/// except creating the preview layer and converting its points.
private final class VideoPipeline: NSObject, @unchecked Sendable, AVCapturePhotoCaptureDelegate, AVCaptureDepthDataOutputDelegate {
    private let session = AVCaptureSession()
    private let output = AVCapturePhotoOutput()
    private let depthOutput = AVCaptureDepthDataOutput()
    private let queue = DispatchQueue(label: "CaptureKit.video")
    private let depthQueue = DispatchQueue(label: "CaptureKit.video.depth")
    private var device: AVCaptureDevice?
    private var input: AVCaptureDeviceInput?
    private var hardware: PhotoLensHardware?
    private var current: PhotoDeviceSetup?
    private var observations: [NSKeyValueObservation] = []
    private var pending: [Int64: CheckedContinuation<Data, any Error>] = [:]
    private var lastDepthReading: CFTimeInterval = 0

    var events: PipelineEvents?
    var configureControls: (@Sendable (AVCaptureSession, AVCaptureDevice) -> Void)?

    /// Starts with `lens`; returns what the cameras offer.
    func start(lens: PhotoLens) -> PhotoLensHardware {
        queue.sync {
            let hardware = self.hardware ?? Self.discover()
            self.hardware = hardware
            if current == nil { configure(hardware.setup(for: lens)) }
            if !session.isRunning { session.startRunning() }
            return hardware
        }
    }

    func stop() {
        queue.sync { if session.isRunning { session.stopRunning() } }
    }

    /// Adds Camera Control's controls again for the device in use, as `configure` does.
    func reinstallControls() {
        queue.sync {
            guard session.supportsControls, let configureControls, let device else { return }
            session.beginConfiguration()
            defer { session.commitConfiguration() }
            session.controls.forEach { session.removeControl($0) }
            configureControls(session, device)
        }
    }

    func apply(lens: PhotoLens, autoMacro: Bool) {
        queue.sync {
            guard let hardware else { return }
            let setup = hardware.setup(for: lens, autoMacro: autoMacro)
            if setup.device == current?.device, let device {
                zoom(device, to: setup)
                current = setup
            } else {
                configure(setup)
            }
        }
    }

    /// What the back cameras offer.
    private static func discover() -> PhotoLensHardware {
        let lidar = AVCaptureDevice.default(.builtInLiDARDepthCamera, for: .video, position: .back) != nil
        for (type, virtual) in [(AVCaptureDevice.DeviceType.builtInTripleCamera, PhotoLensHardware.Virtual.triple),
                                (.builtInDualWideCamera, .dualWide), (.builtInDualCamera, .dual)] {
            if let device = AVCaptureDevice.default(type, for: .video, position: .back) {
                return PhotoLensHardware(virtual: virtual,
                                         switchOverZoomFactors: device.virtualDeviceSwitchOverVideoZoomFactors.map { $0.doubleValue },
                                         maxZoomFactor: Double(device.maxAvailableVideoZoomFactor),
                                         hasLiDARDepthCamera: lidar)
            }
        }
        return PhotoLensHardware(virtual: .none, hasLiDARDepthCamera: lidar)
    }

    private static func captureDevice(for setup: PhotoDeviceSetup) -> AVCaptureDevice? {
        let types: [AVCaptureDevice.DeviceType] = switch setup.device {
        case .lidarDepth: [.builtInLiDARDepthCamera]
        case .virtual: [.builtInTripleCamera, .builtInDualWideCamera, .builtInDualCamera]
        case .wide: [.builtInWideAngleCamera]
        }
        return types.lazy.compactMap { AVCaptureDevice.default($0, for: .video, position: .back) }.first
            ?? AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)
    }

    /// Sets the session up for `setup`, replacing the device when it changes.
    private func configure(_ setup: PhotoDeviceSetup) {
        guard let camera = Self.captureDevice(for: setup) else { return }
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        observations = []
        session.controls.forEach { session.removeControl($0) }
        if let input { session.removeInput(input) }
        if session.outputs.contains(depthOutput) { session.removeOutput(depthOutput) }

        session.sessionPreset = .photo
        guard let newInput = try? AVCaptureDeviceInput(device: camera), session.canAddInput(newInput) else { return }
        session.addInput(newInput)
        input = newInput
        device = camera
        if !session.outputs.contains(output), session.canAddOutput(output) {
            session.addOutput(output)
        }
        output.maxPhotoQualityPrioritization = .quality

        var depth = false
        if setup.depth, Self.chooseDepthFormat(camera) {
            session.sessionPreset = .inputPriority
            depth = output.isDepthDataDeliverySupported
            if session.canAddOutput(depthOutput) {
                session.addOutput(depthOutput)
                depthOutput.isFilteringEnabled = true
                depthOutput.setDelegate(self, callbackQueue: depthQueue)
            }
        }
        output.isDepthDataDeliveryEnabled = depth
        let minimumFocus: Float = camera.minimumFocusDistance > 0 ? Float(camera.minimumFocusDistance) / 1000 : 0.2

        zoom(camera, to: setup)
        reduceLowLightNoise()
        if session.supportsControls, let configureControls { configureControls(session, camera) }
        observe(camera)

        var applied = setup
        applied.depth = depth
        current = applied
        let isUltraWide = camera.activePrimaryConstituent?.deviceType == .builtInUltraWideCamera
        if let report = events?.setup { Task { @MainActor in report(applied, isUltraWide, minimumFocus) } }
    }

    /// The largest photo format with LiDAR depth, and its largest depth format.
    private static func chooseDepthFormat(_ camera: AVCaptureDevice) -> Bool {
        let formats = camera.formats.filter { !$0.supportedDepthDataFormats.isEmpty && !$0.isVideoBinned }
        guard let format = formats.max(by: { a, b in
            let da = a.formatDescription.dimensions, db = b.formatDescription.dimensions
            return Int(da.width) * Int(da.height) < Int(db.width) * Int(db.height)
        }) else { return false }
        let depthFormat = format.supportedDepthDataFormats
            .filter { [kCVPixelFormatType_DepthFloat32, kCVPixelFormatType_DepthFloat16].contains($0.formatDescription.mediaSubType.rawValue) }
            .max { a, b in a.formatDescription.dimensions.width < b.formatDescription.dimensions.width }
        guard let depthFormat, (try? camera.lockForConfiguration()) != nil else { return false }
        camera.activeFormat = format
        camera.activeDepthDataFormat = depthFormat
        camera.unlockForConfiguration()
        return true
    }

    private func zoom(_ camera: AVCaptureDevice, to setup: PhotoDeviceSetup) {
        guard (try? camera.lockForConfiguration()) != nil else { return }
        defer { camera.unlockForConfiguration() }
        if camera.activePrimaryConstituentDeviceSwitchingBehavior != .unsupported {
            camera.setPrimaryConstituentDeviceSwitchingBehavior(setup.automaticSwitching ? .auto : .locked,
                                                                restrictedSwitchingBehaviorConditions: [])
        }
        let factor = CGFloat(setup.zoomFactor)
        camera.videoZoomFactor = min(max(factor, camera.minAvailableVideoZoomFactor), camera.maxAvailableVideoZoomFactor)
    }

    /// Low-light video noise reduction on every connection that supports it (iOS 27); the
    /// preview is what the person frames with in a dim room.
    private func reduceLowLightNoise() {
        guard #available(iOS 27, *) else { return }
        for connection in session.connections where connection.isLowLightVideoNoiseReductionSupported {
            connection.automaticallyEnablesLowLightVideoNoiseReduction = true
        }
    }

    private func observe(_ camera: AVCaptureDevice) {
        let events = self.events
        observations.append(camera.observe(\.systemPressureState, options: [.initial, .new]) { device, _ in
            let state = device.systemPressureState
            let name = switch state.level {
            case .fair: "fair"
            case .serious: "serious"
            case .critical: "critical"
            case .shutdown: "shutdown"
            default: "nominal"
            }
            let pressure = CameraPressure(captureLevel: name, factors: state.factors.rawValue)
            if let report = events?.pressure { Task { @MainActor in report(pressure) } }
        })
        guard camera.isVirtualDevice else { return }
        observations.append(camera.observe(\.activePrimaryConstituent, options: [.new]) { device, _ in
            let isUltraWide = device.activePrimaryConstituent?.deviceType == .builtInUltraWideCamera
            let time = CACurrentMediaTime()
            if let report = events?.macroActive { Task { @MainActor in report(isUltraWide, time) } }
        })
    }

    // MARK: Focus

    func focus(at devicePoint: CGPoint, lock: Bool) {
        queue.sync {
            guard let device, (try? device.lockForConfiguration()) != nil else { return }
            defer { device.unlockForConfiguration() }
            if device.isFocusPointOfInterestSupported { device.focusPointOfInterest = devicePoint }
            let focusMode: AVCaptureDevice.FocusMode = lock ? .autoFocus : .continuousAutoFocus
            if device.isFocusModeSupported(focusMode) { device.focusMode = focusMode }
            if device.isExposurePointOfInterestSupported { device.exposurePointOfInterest = devicePoint }
            let exposureMode: AVCaptureDevice.ExposureMode = lock ? .autoExpose : .continuousAutoExposure
            if device.isExposureModeSupported(exposureMode) { device.exposureMode = exposureMode }
            device.isSubjectAreaChangeMonitoringEnabled = !lock
        }
        // `.autoFocus` and `.autoExpose` settle once and then hold: the lock.
    }

    // MARK: The preview

    @MainActor func makePreviewView() -> PreviewView {
        let view = PreviewView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        return view
    }

    /// The current ISO as a share of the format's maximum.
    func isoFraction() -> Double? {
        guard let device else { return nil }
        let maxISO = device.activeFormat.maxISO
        return maxISO > 0 ? Double(device.iso / maxISO) : nil
    }

    // MARK: Depth for macro

    func depthDataOutput(_ output: AVCaptureDepthDataOutput, didOutput depthData: AVDepthData, timestamp: CMTime, connection: AVCaptureConnection) {
        let now = CACurrentMediaTime()
        guard now - lastDepthReading > 0.25 else { return }
        lastDepthReading = now
        let map = depthData.converting(toDepthDataType: kCVPixelFormatType_DepthFloat32).depthDataMap
        CVPixelBufferLockBaseAddress(map, .readOnly)
        var meters: Float?
        if let base = CVPixelBufferGetBaseAddress(map) {
            let row = base.advanced(by: CVPixelBufferGetHeight(map) / 2 * CVPixelBufferGetBytesPerRow(map))
            let value = row.assumingMemoryBound(to: Float32.self)[CVPixelBufferGetWidth(map) / 2]
            meters = value.isFinite && value > 0 ? value : nil
        }
        CVPixelBufferUnlockBaseAddress(map, .readOnly)
        if let report = events?.centerDepth { Task { @MainActor in report(meters) } }
    }

    // MARK: Photos

    func capturePhoto() async throws -> Data {
        try await withCheckedThrowingContinuation { continuation in
            queue.async { [self] in
                guard session.isRunning else { return continuation.resume(throwing: CameraEngineError.notRunning) }
                let settings = output.availablePhotoCodecTypes.contains(.hevc)
                    ? AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.hevc])
                    : AVCapturePhotoSettings()
                settings.photoQualityPrioritization = .quality
                if output.isDepthDataDeliveryEnabled {
                    settings.isDepthDataDeliveryEnabled = true
                    settings.embedsDepthDataInPhoto = true
                }
                pending[settings.uniqueID] = continuation
                output.capturePhoto(with: settings, delegate: self)
            }
        }
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: (any Error)?) {
        let id = photo.resolvedSettings.uniqueID
        let result: Result<Data, any Error>
        if let error { result = .failure(error) }
        else if let data = photo.fileDataRepresentation() { result = .success(data) }
        else { result = .failure(CameraEngineError.noImage) }
        queue.async { [self] in
            pending.removeValue(forKey: id)?.resume(with: result)
        }
    }
}

private final class PreviewView: UIView {
    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
    var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
}
#endif
