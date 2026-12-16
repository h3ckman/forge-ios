// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

// What every capture entry sits on: the generated desk feed (or the marked placeholder, or the
// printer's feed) on an always-dark surface (rule 48), with the entry's pieces laid over it in the
// feed's own coordinates, so overlays land on the bin through `CaptureScene.project`.

extension EntryControl {
    /// What's under the pieces: the generated desk, the same desk in a dim room, the marked
    /// placeholder where the camera sits, or a printer's camera.
    static let captureFeed = choice("feed", "Feed", ["Desk", "Dim Room", "Placeholder", "Printer"])
    /// The phone drifts in the hand, and the overlays follow the bin.
    static let captureDrift = toggle("drift", "Handheld drift")
}

/// The feed and its overlays, framed like a phone's camera on the stage.
struct CaptureStage<Content: View>: View {
    let context: EntryContext
    var overlay: CaptureFeed.Overlay = .none
    var condition: CaptureFeed.Condition?
    var base: CaptureViewpoint = .standard
    /// Walk around the bin instead of drifting.
    var orbits = false
    var coverage = 1.0
    var height: CGFloat = 440
    var width: CGFloat = 460
    @ViewBuilder let content: (CGSize, CaptureViewpoint) -> Content
    @Environment(\.isGallerySnapshot) private var isSnapshot

    private var moves: Bool { !isSnapshot && (orbits || context.flag("drift")) }

    var body: some View {
        Group {
            if moves {
                TimelineView(.animation(minimumInterval: 1.0 / 30)) { timeline in
                    let time = timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 10_000)
                    frame(orbits ? .orbit(time, around: base) : .handheld(time, around: base))
                }
            } else {
                frame(base)
            }
        }
        .frame(maxWidth: width)
        .frame(height: height)
        .captureSurface()
        .clipShape(.rect(cornerRadius: Tokens.Radius.xl))
    }

    private func frame(_ view: CaptureViewpoint) -> some View {
        feed(view)
            .overlay {
                GeometryReader { proxy in
                    content(proxy.size, view)
                }
            }
    }

    @ViewBuilder private func feed(_ view: CaptureViewpoint) -> some View {
        switch context.choice("feed") {
        case "Placeholder": CameraPlaceholder()
        case "Printer": PrintFeed(subject: .bin, moment: PrintFeed.stillMoment, showsTimestamp: false)
        case "Dim Room": CaptureFeed(condition: .dim, overlay: overlay, viewpoint: view, coverage: coverage)
        default: CaptureFeed(condition: condition ?? .daylight, overlay: overlay, viewpoint: view, coverage: coverage)
        }
    }
}

extension CaptureViewpoint {
    /// The bin's bounds on a screen of `size`, padded.
    func subjectFrame(in size: CGSize, padding: CGFloat = Tokens.Spacing.m) -> CGRect {
        let corners = CaptureScene.subjectBox(from: self, in: size).corners
        let xs = corners.map(\.x), ys = corners.map(\.y)
        return CGRect(x: (xs.min() ?? 0) - padding, y: (ys.min() ?? 0) - padding,
                      width: (xs.max() ?? 0) - (xs.min() ?? 0) + padding * 2, height: (ys.max() ?? 0) - (ys.min() ?? 0) + padding * 2)
    }

    /// A point on the bin or the desk, on a screen of `size`.
    func point(_ x: Double, _ y: Double, _ z: Double, in size: CGSize) -> CGPoint {
        CaptureScene.project(SIMD3(x, y, z), from: self, in: size) ?? CGPoint(x: size.width / 2, y: size.height / 2)
    }

    /// The bin's corner `index` on the screen.
    func corner(_ index: Int, in size: CGSize) -> CGPoint {
        CaptureScene.project(CaptureScene.subjectCorners[index], from: self, in: size) ?? .zero
    }
}

extension EntryContext {
    /// "84 mm", "3.31 in": a length on the bin, whole millimeters.
    func captureLength(_ millimeters: Double) -> String { length(millimeters, fractionDigits: 0) }

    /// The bin's size: "84 × 42 × 35 mm".
    var captureBinSize: String {
        "\(captureLength(84)) × \(captureLength(42)) × \(captureLength(35))"
    }

    /// The depth reading's tolerance as words: "LiDAR ±2 mm".
    func captureTolerance(_ millimeters: Double, source: String = "LiDAR") -> String {
        text("\(source) ±\(length(millimeters, fractionDigits: 0))")
    }
}

/// A coaching hint the samples use, with the feed condition it goes with.
struct CaptureHint: Identifiable, Equatable {
    let id: String
    let text: String
    let long: String
    let systemImage: String
    let tone: CoachingCapsule.Tone
    var condition: CaptureFeed.Condition = .daylight
    var distance: Double?

    static let all: [CaptureHint] = [
        CaptureHint(id: "point", text: "Point at the part", long: "Point the camera at the part you want to measure",
                    systemImage: "viewfinder", tone: .guide),
        CaptureHint(id: "closer", text: "Move closer", long: "Move a little closer to the part",
                    systemImage: "arrow.down.forward.and.arrow.up.backward", tone: .guide, distance: 300),
        CaptureHint(id: "walk", text: "Walk slowly around it", long: "Walk slowly all the way around the part",
                    systemImage: "figure.walk.motion", tone: .guide),
        CaptureHint(id: "slow", text: "Slow down", long: "Slow down so each photo stays sharp",
                    systemImage: "tortoise.fill", tone: .caution, condition: .motionBlur),
        CaptureHint(id: "light", text: "More light", long: "It's too dark here: turn on a light or the torch",
                    systemImage: "lightbulb.max.fill", tone: .caution, condition: .dim),
        CaptureHint(id: "glare", text: "Too bright", long: "Move out of the window's glare",
                    systemImage: "sun.max.trianglebadge.exclamationmark.fill", tone: .caution, condition: .bright),
        CaptureHint(id: "done", text: "All sides covered", long: "Every side is covered: you can finish",
                    systemImage: "checkmark.circle.fill", tone: .done),
    ]

    static func named(_ id: String) -> CaptureHint { all.first { $0.id == id } ?? all[0] }
}

extension EntryContext {
    @MainActor func coaching(_ hint: CaptureHint) -> CoachingCapsule {
        CoachingCapsule(Text(text(hint.text, long: hint.long)),
                        detail: hint.distance.map { Text(text("About \(captureLength($0)) away")) },
                        systemImage: hint.systemImage, tone: hint.tone)
    }
}

/// A thumbnail of the desk, for the last-capture button.
struct CaptureThumbnail: View {
    var yaw = -24.0

    var body: some View {
        CaptureFeed(viewpoint: CaptureViewpoint(yaw: yaw, elevation: 40, distance: 230))
    }
}
