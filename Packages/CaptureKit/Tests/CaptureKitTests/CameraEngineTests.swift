// SPDX-License-Identifier: MPL-2.0
import Foundation
import simd
import Testing
@testable import CaptureKit

@Suite("Which camera engine runs")
struct EngineChoiceTests {
    static let lidar = CameraHardware(hasBackCamera: true, hasLiDAR: true, supportsObjectCapture: true)
    static let cameraOnly = CameraHardware(hasBackCamera: true, hasLiDAR: false)

    @Test func partMeasuresWithARKitWhereThereIsLiDAR() {
        #expect(CameraEngineKind.for(goal: .part, hardware: Self.lidar) == .arKit)
        #expect(CameraEngineKind.for(goal: .part, hardware: Self.cameraOnly) == .avFoundation)
    }

    @Test func scanPhotosAlwaysUseAVFoundation() {
        #expect(CameraEngineKind.for(goal: .scan, hardware: Self.lidar) == .avFoundation)
        #expect(CameraEngineKind.for(goal: .scan, hardware: Self.cameraOnly) == .avFoundation)
    }

    @Test func theWalkAroundIsObjectCapturesWhereItRuns() {
        #expect(CameraEngineKind.for(goal: .walkAround, hardware: Self.lidar) == .objectCapture)
        #expect(CameraEngineKind.for(goal: .walkAround, hardware: Self.cameraOnly) == .avFoundation)
    }

    @Test func noCameraNoEngine() {
        for goal in CameraGoal.allCases {
            #expect(CameraEngineKind.for(goal: goal, hardware: .none) == .none)
        }
        // LiDAR or Object Capture without a camera means nothing.
        #expect(CameraHardware(hasBackCamera: false, hasLiDAR: true, supportsObjectCapture: true) == .none)
    }

    @Test func theAppIsToldWhatItAlwaysWas() {
        #expect(CameraEngineKind.arKit.backend == .lidar)
        #expect(CameraEngineKind.avFoundation.backend == .camera)
        #expect(CameraEngineKind.objectCapture.backend == .unavailable)
        #expect(CameraEngineKind.none.backend == .unavailable)
    }
}

/// Logs what each engine is asked to do, and checks two never hold the camera at once.
@MainActor
final class EngineLog {
    var events: [String] = []
    var running: Set<String> = []
    var overlapped = false
}

@MainActor
final class LoggingEngine: CameraEngine {
    let kind: CameraEngineKind
    let log: EngineLog
    var onReading: (@MainActor (CameraReading) -> Void)?
    init(_ kind: CameraEngineKind, log: EngineLog) { self.kind = kind; self.log = log }
    var name: String { "\(kind)" }
    var backend: CameraBackend { kind.backend }
    var canMeasure: Bool { kind == .arKit }
    var needsCameraAccess: Bool { false }
    func start() async {
        if !log.running.isEmpty { log.overlapped = true }
        log.running.insert(name)
        log.events.append("start \(name)")
        onReading?(CameraReading(light: .good, centerDistance: kind == .arKit ? 0.4 : nil, tracking: kind == .arKit ? .normal : .unavailable))
    }
    func stop() async {
        await Task.yield()  // letting go of the camera takes a moment
        log.running.remove(name)
        log.events.append("stop \(name)")
    }
    func takePhoto() async throws -> EnginePhoto { EnginePhoto(data: Data([1])) }
    func depthPoint(at viewPoint: CGPoint) -> DepthPoint? { nil }
    func addMarker(at point: DepthPoint) {}
    func clearMarkers() { log.events.append("clear \(name)") }
}

@Suite("Switching engines")
@MainActor
struct EngineSwitchingTests {
    func camera(_ hardware: CameraHardware = EngineChoiceTests.lidar, goal: CameraGoal = .part,
                beforeFirstStart: (@MainActor () async -> Void)? = nil) -> (LiveCamera, EngineLog) {
        let log = EngineLog()
        return (LiveCamera(hardware: hardware, goal: goal, beforeFirstStart: beforeFirstStart,
                           makeEngine: { LoggingEngine($0, log: log) }), log)
    }

    /// The first start's wait, counted; `leaves` stops the camera during it, as leaving the tab does.
    @MainActor final class Wait {
        var count = 0
        var leaves = false
        weak var camera: LiveCamera?
        func run() {
            count += 1
            if leaves { camera?.stop() }
        }
    }

    @Test func leavingDuringTheFirstStartsWaitStartsNothing() async {
        let wait = Wait()
        wait.leaves = true
        let (camera, log) = camera(beforeFirstStart: { wait.run() })
        wait.camera = camera
        await camera.start()
        #expect(wait.count == 1)
        #expect(log.events.isEmpty)
        #expect(!camera.isRunning)
        // Access is settled before the wait, so the page can show the preview's place.
        #expect(camera.access == .granted)
    }

    @Test func onlyTheFirstStartWaits() async {
        let wait = Wait()
        let (camera, log) = camera(beforeFirstStart: { wait.run() })
        await camera.start()
        camera.stop()
        await camera.start()
        #expect(wait.count == 1)
        #expect(log.events == ["start arKit", "stop arKit", "start arKit"])
    }

    @Test func theDefaultGoalKeepsTodaysChoice() {
        #expect(camera().0.engine == .arKit)
        #expect(camera().0.backend == .lidar)
        #expect(camera().0.canMeasure)
        #expect(camera(EngineChoiceTests.cameraOnly).0.backend == .camera)
        #expect(camera(.none).0.backend == .unavailable)
    }

    @Test func switchingStopsOneEngineBeforeStartingTheOther() async {
        let (camera, log) = camera()
        await camera.start()
        await camera.setGoal(.scan)
        #expect(camera.engine == .avFoundation)
        #expect(camera.isRunning)
        #expect(!camera.canMeasure)
        await camera.setGoal(.part)
        #expect(log.events == ["start arKit", "stop arKit", "clear arKit", "start avFoundation",
                               "stop avFoundation", "clear avFoundation", "start arKit"])
        #expect(!log.overlapped)
    }

    @Test func readingsFromTheOldEngineDontLinger() async {
        let (camera, _) = camera()
        await camera.start()
        #expect(camera.conditions.centerDistance == 0.4)
        await camera.setGoal(.scan)
        #expect(camera.conditions.centerDistance == nil)
        #expect(camera.conditions.tracking == .unavailable)
    }

    @Test func aStoppedCameraSwitchesWithoutStarting() async {
        let (camera, log) = camera()
        await camera.setGoal(.scan)
        #expect(camera.engine == .avFoundation)
        #expect(!camera.isRunning)
        #expect(log.events == ["clear arKit"])
    }

    @Test func theSameEngineIsNotRestarted() async {
        let (camera, log) = camera(EngineChoiceTests.cameraOnly)
        await camera.start()
        await camera.setGoal(.scan)
        #expect(log.events == ["start avFoundation"])
    }

    @Test func theWalkAroundLetsGoOfTheCameraAndComesBack() async {
        let (camera, log) = camera()
        await camera.start()
        await camera.setGoal(.walkAround)
        #expect(camera.engine == .objectCapture)
        #expect(!camera.isRunning)
        await camera.setGoal(.part)
        #expect(camera.isRunning)
        #expect(log.events.filter { $0.hasPrefix("start") } == ["start arKit", "start arKit"])  // Object Capture runs elsewhere
        #expect(!log.overlapped)
    }

    @Test func stopThenStartRunsInOrder() async {
        let (camera, log) = camera()
        await camera.start()
        camera.stop()
        await camera.start()
        #expect(log.events == ["start arKit", "stop arKit", "start arKit"])
        #expect(!log.overlapped)
    }

    /// Measuring in Scan runs ARKit, then hands back to AVFoundation (decided 2026-12-13).
    @Test func measuringInScanRunsARKitAndComesBack() async {
        let (camera, log) = camera(goal: .scan)
        await camera.start()
        #expect(camera.engine(measuring: true) == .arKit)
        await camera.setMeasuring(true)
        #expect(camera.engine == .arKit)
        #expect(camera.canMeasure)
        #expect(camera.goal == .scan)
        await camera.setMeasuring(false)
        #expect(camera.engine == .avFoundation)
        #expect(log.events.filter { $0.hasPrefix("start") } == ["start avFoundation", "start arKit", "start avFoundation"])
        #expect(!log.overlapped)
    }

    @Test func measuringInPartOrWithoutLiDARKeepsTheEngine() async {
        let (part, partLog) = camera(goal: .part)
        await part.start()
        await part.setMeasuring(true)
        #expect(partLog.events == ["start arKit"])

        let (scan, scanLog) = camera(EngineChoiceTests.cameraOnly, goal: .scan)
        await scan.start()
        await scan.setMeasuring(true)
        #expect(scan.engine == .avFoundation)
        #expect(!scan.canMeasure)
        #expect(scanLog.events == ["start avFoundation"])
    }

    @Test func aGoalChangeEndsMeasuring() async {
        let (camera, _) = camera(goal: .scan)
        await camera.start()
        await camera.setMeasuring(true)
        await camera.setGoal(.scan)
        #expect(!camera.isMeasuring)
        #expect(camera.engine == .avFoundation)
    }

    @Test func photosCountAndCoverPerEngine() async throws {
        let (camera, _) = camera()
        await #expect(throws: CameraEngineError.self) { try await camera.takePhoto() }
        await camera.start()
        _ = try await camera.takePhoto()
        #expect(camera.conditions.photoCount == 1)
        #expect(camera.conditions.coverage.center == nil)  // this engine reports no pose
    }
}
