// SPDX-License-Identifier: AGPL-3.0-only
import CaptureKit
import ProjectFormat
import Testing
@testable import Forge

/// The camera's one line of coaching, in its order: measuring, then a notice, then the phone's
/// heat or battery, then the scene, then the goal's next step (create.md, *One hint at a time*).
@Suite("Camera: one hint at a time") @MainActor
struct CameraCoachingTests {
    /// A live Part camera with nothing to say but the goal's step.
    static func coaching(_ change: (inout CameraCoaching) -> Void = { _ in }) -> CameraCoaching {
        var coaching = CameraCoaching(notice: nil, measuring: nil, conditions: CaptureConditions(), isLive: true, readsDistance: true,
                                      goal: .part, hasDimensions: false, partIsReady: false, findsObjects: true, photoCount: 0)
        change(&coaching)
        return coaching
    }

    static let warm = CameraPressure(level: .serious, factors: .systemTemperature)
    static let dark = CaptureConditions(light: .dark, tracking: .normal)

    @Test("Measuring comes first, even over a notice and a warm phone")
    func measuringFirst() {
        let hint = Self.coaching {
            $0.measuring = .secondPoint
            $0.notice = .photoKept(count: 3, goal: .part)
            $0.conditions.pressure = Self.warm
        }.hint
        #expect(hint == .measuring(.secondPoint))
    }

    @Test("A notice comes before what the camera needs")
    func noticeBeforeConditions() {
        let hint = Self.coaching {
            $0.notice = .sizesAdded(rough: 1)
            $0.conditions = Self.dark
            $0.conditions.pressure = Self.warm
        }.hint
        #expect(hint == .notice(.sizesAdded(rough: 1)))
    }

    @Test("The phone's heat comes before the scene")
    func pressureBeforeScene() {
        let hint = Self.coaching {
            $0.conditions = Self.dark
            $0.conditions.pressure = Self.warm
        }.hint
        #expect(hint == .pressure(.phoneWarm))
    }

    @Test("The scene comes before the goal's step")
    func sceneBeforeGoal() {
        let hint = Self.coaching { $0.conditions = Self.dark }.hint
        #expect(hint == .condition(.moreLight, centimeters: nil))
    }

    @Test("A distance shows only from a live depth camera")
    func distanceNeedsLiDAR() {
        let far = CaptureConditions(light: .good, centerDistance: 1.62, tracking: .normal)
        #expect(Self.coaching { $0.conditions = far }.hint == .condition(.moveCloser, centimeters: 162))
        #expect(Self.coaching { $0.conditions = far; $0.readsDistance = false }.hint == .condition(.moveCloser, centimeters: nil))
    }

    @Test("Part's steps follow what the draft has")
    func partSteps() {
        #expect(Self.coaching().hint == .goal(.pointAndUse))
        #expect(Self.coaching { $0.findsObjects = false }.hint == .goal(.measureOrEnter))
        #expect(Self.coaching { $0.hasDimensions = true }.hint == .goal(.choose))
        #expect(Self.coaching { $0.hasDimensions = true; $0.partIsReady = true }.hint == .goal(.ready))
    }

    @Test("Scan coaches until its first photo, then says nothing")
    func scanSteps() {
        #expect(Self.coaching { $0.goal = .scan }.hint == .goal(.photosAllRound))
        #expect(Self.coaching { $0.goal = .scan; $0.photoCount = 4 }.hint == nil)
    }

    @Test("Before the camera runs there's no goal step")
    func notLive() {
        #expect(Self.coaching { $0.isLive = false }.hint == nil)
        #expect(Self.coaching { $0.isLive = false; $0.measuring = .firstPoint }.hint == .measuring(.firstPoint))
    }

    @Test("Each hint has its own id, so a new one replaces the last")
    func ids() {
        #expect(CameraCoaching.Hint.goal(.ready).id != CameraCoaching.Hint.goal(.choose).id)
        #expect(CameraCoaching.Hint.notice(.photoKept(count: 1, goal: .scan)).id != CameraCoaching.Hint.notice(.photoKept(count: 2, goal: .scan)).id)
        #expect(CameraCoaching.Hint.notice(.sizesAdded(rough: 0)).tone == .done)
        #expect(CameraCoaching.Hint.condition(.holdSteady, centimeters: nil).tone == .caution)
    }
}
