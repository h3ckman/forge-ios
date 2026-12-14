// SPDX-License-Identifier: MPL-2.0
import Foundation
import Observation
import simd
#if os(iOS)
import ARKit
import AVFoundation
import RealityKit
import SwiftUI  // ObjectCaptureSession is in the RealityKit + SwiftUI overlay
import UIKit
#endif

/// The Create tab's live camera (forge D-45): one object whatever the hardware, running one
/// camera engine at a time, picked by the goal and the device (`CameraEngineKind.for`):
/// - **ARKit** (`ARCamera`, backend `.lidar`): Part on LiDAR devices; measuring, distance, poses.
/// - **AVFoundation** (`PhotoCamera`, backend `.camera`): Scan's photos, and everything on
///   devices without LiDAR; light from ISO.
/// - **Object Capture**: the walk-around runs its own session; this camera stays stopped.
/// - **None** (backend `.unavailable`): the Simulator, or no back camera. The app shows a
///   placeholder and keeps describing, typing measurements, and importing (D-36).
/// Tests and previews pass a `FakeCameraEngine` instead (`init(engine:)`).
@MainActor @Observable
public final class LiveCamera {
    public typealias Backend = CameraBackend
    public typealias Goal = CameraGoal
    public typealias Engine = CameraEngineKind
    public typealias PhotoError = CameraEngineError

    public enum Access: Sendable, Equatable {
        case unknown, granted, denied
    }

    public let hardware: CameraHardware
    public private(set) var goal: Goal
    /// The engine running now (or that will run on `start()`).
    public private(set) var engine: Engine
    public private(set) var access: Access = .unknown
    public private(set) var conditions = CaptureConditions()
    public private(set) var isRunning = false
    /// Measuring, which runs ARKit whatever the goal where there's LiDAR (`setMeasuring`).
    public private(set) var isMeasuring = false

    public var backend: Backend { current.backend }
    /// Tap-to-measure needs real depth.
    public var canMeasure: Bool { current.canMeasure }
    /// The engine itself, for what only it can do (ARKit's frames, AVFoundation's lenses).
    public var currentEngine: any CameraEngine { current }

    /// Whether this device can run a guided Object Capture session. Asked once: the first
    /// answer loads Object Capture, and screens read this while they draw.
    public static let supportsObjectCapture: Bool = {
        #if os(iOS) && !targetEnvironment(simulator)
        ObjectCaptureSession.isSupported
        #else
        false
        #endif
    }()

    private var current: any CameraEngine
    @ObservationIgnored private let makeEngine: @MainActor (Engine) -> any CameraEngine
    @ObservationIgnored private let fixedEngine: Bool
    @ObservationIgnored private var engines: [Engine: any CameraEngine] = [:]
    /// Starts, stops and switches run one after another, so two engines never hold the camera.
    @ObservationIgnored private var queue: Task<Void, Never>?
    /// What the app last asked for: kept across a switch, so the next engine starts if wanted.
    @ObservationIgnored private var wantsToRun = false
    /// What the first start waits for once access is granted. An engine builds its view on
    /// the main thread when it first starts (RealityKit's `ARView` takes about a second the
    /// first time), so the screen that opened the camera finishes its transition first and
    /// the camera fades in after it (forge-ios#230). Nothing for fakes.
    @ObservationIgnored private let beforeFirstStart: (@MainActor () async -> Void)?
    @ObservationIgnored private var hasStarted = false

    /// Long enough for a tab switch or a push to finish.
    static let settle: @MainActor () async -> Void = { try? await Task.sleep(for: .milliseconds(400)) }
    #if os(iOS)
    @ObservationIgnored private weak var container: PreviewContainer?
    #endif

    /// The camera for `goal` on this device. `backend` stands for the device: `.lidar` has
    /// LiDAR and a camera, `.camera` only a camera, `.unavailable` neither.
    public convenience init(backend: Backend = LiveCamera.detectBackend(), goal: Goal = .part) {
        let hardware = CameraHardware(hasBackCamera: backend != .unavailable, hasLiDAR: backend == .lidar,
                                      supportsObjectCapture: Self.supportsObjectCapture)
        self.init(hardware: hardware, goal: goal, makeEngine: Self.realEngine)
    }

    /// A camera that always runs `engine`, whatever the goal: for tests and previews.
    public init(engine: some CameraEngine, goal: Goal = .part) {
        hardware = CameraHardware(hasBackCamera: engine.backend != .unavailable, hasLiDAR: engine.canMeasure)
        self.goal = goal
        self.engine = engine.kind
        current = engine
        makeEngine = { _ in engine }
        fixedEngine = true
        beforeFirstStart = nil
        connect(engine)
    }

    init(hardware: CameraHardware, goal: Goal, beforeFirstStart: (@MainActor () async -> Void)? = LiveCamera.settle,
         makeEngine: @escaping @MainActor (Engine) -> any CameraEngine) {
        self.hardware = hardware
        self.goal = goal
        self.makeEngine = makeEngine
        self.beforeFirstStart = beforeFirstStart
        fixedEngine = false
        let kind = Engine.for(goal: goal, hardware: hardware)
        engine = kind
        current = makeEngine(kind)
        engines[kind] = current
        connect(current)
    }

    /// LiDAR where the device has it, otherwise the back camera, otherwise nothing.
    public static func detectBackend() -> Backend {
        #if os(iOS)
        if ARCamera.isSupported { return .lidar }
        if PhotoCamera.isSupported { return .camera }
        #endif
        return .unavailable
    }

    private static func realEngine(_ kind: Engine) -> any CameraEngine {
        #if os(iOS)
        switch kind {
        case .arKit: return ARCamera()
        case .avFoundation: return PhotoCamera()
        case .objectCapture, .none: return UnavailableCameraEngine(kind: kind)
        }
        #else
        return UnavailableCameraEngine(kind: kind)
        #endif
    }

    private func connect(_ engine: any CameraEngine) {
        engine.onReading = { [weak self] reading in self?.update(with: reading) }
    }

    private func update(with reading: CameraReading) {
        conditions.light = reading.light
        conditions.centerDistance = reading.centerDistance
        conditions.tracking = reading.tracking
        conditions.pressure = reading.pressure
    }

    /// Runs `work` after everything queued before it.
    private func enqueue(_ work: @escaping @MainActor () async -> Void) -> Task<Void, Never> {
        let previous = queue
        let task = Task { @MainActor in
            await previous?.value
            await work()
        }
        queue = task
        return task
    }

    // MARK: Running

    /// Asks for camera access if needed, then starts the camera and shows it in the preview.
    /// The preview stays empty (showing what's behind it) until the camera has started.
    public func start() async {
        wantsToRun = true
        await enqueue { [weak self] in await self?.startNow() }.value
    }

    private func startNow() async {
        guard wantsToRun, current.backend != .unavailable, !isRunning else { return }
        if current.needsCameraAccess {
            access = await Self.requestAccess()
            guard access == .granted else { return }
        } else {
            access = .granted
        }
        if !hasStarted, let beforeFirstStart {
            await beforeFirstStart()
            guard wantsToRun, !isRunning else { return }
        }
        hasStarted = true
        await current.start()
        isRunning = true
        #if os(iOS)
        if let container, container.engine != engine {
            container.show(current.makePreviewView(), of: engine)
        }
        #endif
    }

    private static func requestAccess() async -> Access {
        #if os(iOS)
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: return .granted
        case .notDetermined: return await AVCaptureDevice.requestAccess(for: .video) ? .granted : .denied
        default: return .denied
        }
        #else
        return .denied
        #endif
    }

    /// Stops the camera (leaving the tab, or before Object Capture takes it over).
    public func stop() {
        wantsToRun = false
        guard isRunning else { return }
        isRunning = false
        let engine = current
        _ = enqueue { await engine.stop() }
    }

    /// Waits for everything asked of the camera so far (a stop, a switch) to finish.
    public func settle() async {
        await queue?.value
    }

    /// Changes the goal, and the engine with it where it differs: the running engine stops
    /// (and lets go of the camera) before the next starts. Coverage and the photo count stay.
    public func setGoal(_ goal: Goal) async {
        self.goal = goal
        isMeasuring = false
        guard !fixedEngine else { return }
        let next = Engine.for(goal: goal, hardware: hardware)
        await enqueue { [weak self] in await self?.switchNow(to: next) }.value
    }

    /// The engine `setMeasuring(_:)` runs: measuring takes the points in one tracked world,
    /// which only ARKit gives, so it runs Part's engine whatever the goal.
    public func engine(measuring: Bool) -> Engine {
        Engine.for(goal: measuring ? .part : goal, hardware: hardware)
    }

    /// Starts or ends measuring. In Scan on a LiDAR device this swaps AVFoundation for ARKit
    /// and back, as a goal change does (decided 2026-12-13, create-camera plan); elsewhere the
    /// engine stays. Lens choice and focus come back with AVFoundation.
    public func setMeasuring(_ measuring: Bool) async {
        isMeasuring = measuring
        guard !fixedEngine else { return }
        let next = engine(measuring: measuring)
        await enqueue { [weak self] in await self?.switchNow(to: next) }.value
    }

    private func switchNow(to next: Engine) async {
        guard next != engine else { return }
        if isRunning {
            await current.stop()
            isRunning = false
        }
        current.onReading = nil
        current.clearMarkers()
        let engine = engines[next] ?? makeEngine(next)
        engines[next] = engine
        connect(engine)
        current = engine
        self.engine = next
        update(with: CameraReading())
        await startNow()
    }

    // MARK: Measuring

    /// The point under `viewPoint` (in the preview view's coordinates), from depth.
    /// `nil` without depth, before the first depth frame, or where depth is missing.
    public func depthPoint(at viewPoint: CGPoint) -> DepthPoint? {
        current.depthPoint(at: viewPoint)
    }

    /// Shows a small dot at `point` on the camera view.
    public func addMarker(at point: DepthPoint) {
        current.addMarker(at: point)
    }

    /// Starts a new capture: no photos counted, no coverage, no markers.
    public func resetCapture() {
        conditions.coverage = AngleCoverage()
        conditions.photoCount = 0
        clearMarkers()
    }

    public func clearMarkers() {
        current.clearMarkers()
    }

    // MARK: Focus and lenses

    /// Focuses (and exposes, where the engine can) on what's under `viewPoint`; `lock` holds
    /// both for a series. `false` when the running engine can't.
    @discardableResult
    public func focus(at viewPoint: CGPoint, lock: Bool = false) -> Bool {
        isRunning && current.focus(at: viewPoint, lock: lock)
    }

    public func unlockFocus() {
        current.unlockFocus()
    }

    /// The running engine's lens choice, macro and focus lock (Scan's photos); `nil` for
    /// engines without one.
    public var photoControls: PhotoControls? { current.photoControls }

    // MARK: Photos

    /// Takes a photo and returns it as HEIC data. Where the engine tracks the camera it also
    /// records the direction it was taken from, for the coverage indicator.
    public func takePhoto() async throws -> Data {
        try await takePhotoWithDepth().data
    }

    /// Takes a photo, with the depth to keep beside it where the engine gives one (ARKit's
    /// stills); AVFoundation's photos carry theirs inside the HEIC.
    public func takePhotoWithDepth() async throws -> EnginePhoto {
        guard isRunning else { throw PhotoError.notRunning }
        let photo = try await current.takePhoto()
        if let transform = photo.cameraTransform {
            if conditions.coverage.center == nil {
                conditions.coverage.setCenter(photo.centerPoint ?? Self.pointAhead(of: transform, meters: 0.3))
            }
            let position = transform.columns.3
            conditions.coverage.add(cameraPosition: SIMD3(position.x, position.y, position.z))
        }
        conditions.photoCount += 1
        return photo
    }

    private static func pointAhead(of transform: simd_float4x4, meters: Float) -> SIMD3<Float> {
        let p = transform * SIMD4<Float>(0, 0, -meters, 1)
        return SIMD3(p.x, p.y, p.z)
    }

    // MARK: The preview

    #if os(iOS)
    /// The view that shows the camera; it changes what it shows when the engine changes.
    /// It's empty and clear until the camera has started, so building it costs nothing.
    func makePreviewView() -> UIView {
        let view = PreviewContainer()
        if isRunning { view.show(current.makePreviewView(), of: engine, fadingIn: false) }
        container = view
        return view
    }
    #endif
}

#if os(iOS)
/// Holds the running engine's view, filling it, and swaps it when the engine changes. A
/// new view fades in over whatever is behind the container.
private final class PreviewContainer: UIView {
    /// The engine whose view it shows.
    private(set) var engine: CameraEngineKind?

    func show(_ view: UIView, of engine: CameraEngineKind, fadingIn: Bool = true) {
        self.engine = engine
        subviews.forEach { $0.removeFromSuperview() }
        view.frame = bounds
        view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addSubview(view)
        guard fadingIn else { return }
        view.alpha = 0
        UIView.animate(withDuration: 0.25) { view.alpha = 1 }
    }
}
#endif
