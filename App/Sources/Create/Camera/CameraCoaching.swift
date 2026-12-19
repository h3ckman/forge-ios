// SPDX-License-Identifier: AGPL-3.0-only
import CaptureKit
import ForgeUI
import ProjectFormat
import SwiftUI

/// The one line of coaching over the camera (create.md, *One hint at a time*): what just
/// happened, for a moment; else the measuring step; else what the camera needs (the phone's
/// heat or battery first, then the scene); else the goal's next step. A value, so the order is
/// tested without a camera.
struct CameraCoaching: Equatable {
    /// Something that just happened, said once in place of the hint.
    enum Notice: Equatable, Sendable {
        /// A photo was kept: Scan counts toward 20, Part keeps it with the part.
        case photoKept(count: Int, goal: CaptureGoal)
        /// Use added the object's three sizes; `rough` of them too uncertain to count.
        case sizesAdded(rough: Int)
    }

    /// Where measuring is.
    enum MeasuringStep: Equatable, Sendable {
        case firstPoint, secondPoint
        /// The last tap found no depth.
        case noDepth
    }

    /// The goal's next step, once the camera is live.
    enum GoalStep: Equatable, Sendable {
        /// Part, no sizes yet, with the object box: point at it and tap Use.
        case pointAndUse
        /// Part, no sizes yet, without the box: Measure or Enter a Size.
        case measureOrEnter
        /// Part with what it needs: Make It.
        case ready
        /// Part with sizes but no shape or sizes it still needs: Make It chooses.
        case choose
        /// Scan before its first photo.
        case photosAllRound
    }

    enum Hint: Equatable, Sendable {
        case notice(Notice)
        case measuring(MeasuringStep)
        case pressure(CameraPressure.Hint)
        /// A scene hint, with the distance in centimeters when LiDAR reads it.
        case condition(CaptureHint, centimeters: Int?)
        case goal(GoalStep)
    }

    var notice: Notice?
    /// Nil when not measuring.
    var measuring: MeasuringStep?
    var conditions: CaptureConditions
    /// The camera is running; the goal's step and the distance need it.
    var isLive: Bool
    /// The running camera reads depth (LiDAR), so distances are real.
    var readsDistance: Bool
    var goal: CaptureGoal
    var hasDimensions: Bool
    var partIsReady: Bool
    /// Part's object-in-focus box is running (ARKit).
    var findsObjects: Bool
    var photoCount: Int

    /// The hint shown now, or nothing.
    var hint: Hint? {
        if let measuring { return .measuring(measuring) }
        if let notice { return .notice(notice) }
        if let pressure = conditions.pressure.hint { return .pressure(pressure) }
        if let first = conditions.hints.first {
            let centimeters = isLive && readsDistance ? conditions.centerDistance.map { Int(($0 * 100).rounded()) } : nil
            return .condition(first, centimeters: centimeters)
        }
        guard isLive else { return nil }
        switch goal {
        case .part:
            if !hasDimensions { return .goal(findsObjects ? .pointAndUse : .measureOrEnter) }
            return .goal(partIsReady ? .ready : .choose)
        case .scan:
            return photoCount == 0 ? .goal(.photosAllRound) : nil
        }
    }
}

extension CameraCoaching.Hint {
    /// Changes whenever the words do, so a new hint replaces the last with a blur.
    var id: String { String(describing: self) }

    var tone: CoachingCapsule.Tone {
        switch self {
        case .notice: .done
        case .pressure, .condition: .caution
        case .measuring, .goal: .guide
        }
    }

    var systemImage: String {
        switch self {
        case .notice(.photoKept): "photo.fill"
        case .notice(.sizesAdded): "checkmark.circle.fill"
        case .measuring: "ruler"
        case .pressure(.phoneWarm): "thermometer.sun"
        case .pressure(.batteryStrained): "battery.25percent"
        case .condition(let hint, _):
            switch hint {
            case .moreLight: "lightbulb.max"
            case .moveCloser: "arrow.down.right.and.arrow.up.left"
            case .moveBack: "arrow.up.left.and.arrow.down.right"
            case .holdSteady: "hand.raised"
            case .moreAngles: "rotate.3d"
            }
        case .goal: "lightbulb"
        }
    }

    var text: Text {
        switch self {
        case .notice(.photoKept(let count, let goal)):
            goal == .scan
                ? Text("^[\(count) photo](inflect: true) of 20", tableName: "Create", comment: "Camera: a photo was kept in a scan")
                : Text("Photo \(count) kept with this part", tableName: "Create", comment: "Camera: a photo was kept with a part")
        case .notice(.sizesAdded(let rough)):
            rough == 0
                ? Text("Added width, depth and height", tableName: "Create", comment: "Camera: Use added the object's sizes")
                : Text("Added 3 sizes · ^[\(rough) too rough](inflect: true): measure by hand", tableName: "Create",
                       comment: "Camera: Use added sizes, some too uncertain")
        case .measuring(.firstPoint):
            Text("Aim at one end and tap +", tableName: "Create", comment: "Camera: measuring, the first point")
        case .measuring(.secondPoint):
            Text("Now the other end", tableName: "Create", comment: "Camera: measuring, the second point")
        case .measuring(.noDepth):
            Text("No depth there. Try a closer spot", tableName: "Create", comment: "Camera: measuring found no depth")
        case .pressure(.phoneWarm):
            Text("Phone is warm: depth may be less accurate", tableName: "Create", comment: "Camera: the phone is hot")
        case .pressure(.batteryStrained):
            Text("Battery is low: the camera may slow down", tableName: "Create", comment: "Camera: the battery is strained")
        case .condition(let hint, let centimeters):
            Self.text(for: hint, centimeters: centimeters)
        case .goal(.pointAndUse):
            Text("Make a part that fits: point at the object, then tap Use", tableName: "Create", comment: "Camera: Part's first step with LiDAR")
        case .goal(.measureOrEnter):
            Text("Make a part that fits: tap Measure or Enter a Size", tableName: "Create", comment: "Camera: Part's first step without LiDAR")
        case .goal(.ready):
            Text("Ready: tap Make It", tableName: "Create", comment: "Camera: the part has what it needs")
        case .goal(.choose):
            Text("Next: tap Make It to choose what to make", tableName: "Create", comment: "Camera: the part has sizes")
        case .goal(.photosAllRound):
            Text("Copy an object in 3D: take photos all the way round", tableName: "Create", comment: "Camera: Scan's first step")
        }
    }

    private static func text(for hint: CaptureHint, centimeters: Int?) -> Text {
        switch hint {
        case .moreLight:
            Text("More light", tableName: "Create", comment: "Camera: the scene is too dark")
        case .moveCloser:
            centimeters.map { Text("Move closer · \($0) cm", tableName: "Create", comment: "Camera: too far, with the distance") }
                ?? Text("Move closer", tableName: "Create", comment: "Camera: too far")
        case .moveBack:
            centimeters.map { Text("Move back · \($0) cm", tableName: "Create", comment: "Camera: too close, with the distance") }
                ?? Text("Move back", tableName: "Create", comment: "Camera: too close")
        case .holdSteady:
            Text("Hold steady", tableName: "Create", comment: "Camera: the phone is moving")
        case .moreAngles(let missing):
            Text("\(missing) more sides", tableName: "Create", comment: "Camera: sides still to photograph")
        }
    }
}
