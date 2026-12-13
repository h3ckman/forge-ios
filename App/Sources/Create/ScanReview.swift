// SPDX-License-Identifier: AGPL-3.0-only
import CaptureKit
import Foundation
import ProjectFormat
import SwiftUI

/// What the review before building a model says (create-camera plan E7, mockups round 3
/// Flow 6): how well the sides are covered, the one thing worth doing about it, the LiDAR size
/// when the capture has one, and which second action fits. A suggestion only: Make a Model is
/// never blocked.
struct ScanReview: Equatable {
    enum Capture: Equatable {
        /// Photos taken by hand or added from the library.
        case photos(count: Int)
        /// A guided Object Capture walk-around. `live` while its session is still open (the
        /// review at the end of a pass), so another pass is still possible.
        case walkAround(WalkAround, live: Bool)
    }

    var capture: Capture
    /// Which sides the photos see, from the poses pass; `nil` until checked.
    var coverage: PhotoCoverage?
    var size: Size?

    /// What a walk-around did: completed passes around the object, and whether one was after
    /// turning it over.
    struct WalkAround: Equatable, Sendable {
        var photos: Int
        var passes: Int
        var bottomSeen: Bool

        init(photos: Int = 0, passes: Int = 1, bottomSeen: Bool = false) {
            self.photos = photos
            self.passes = passes
            self.bottomSeen = bottomSeen
        }
    }

    /// The object's overall size from LiDAR readings, as the camera measured it (E-AR's box).
    struct Size: Equatable {
        var width: Double
        var depth: Double
        var height: Double
        /// The widest of the three tolerances, mm.
        var toleranceMM: Double?

        /// The newest LiDAR reading of each of the overall width, depth and height prompts;
        /// `nil` unless all three have one.
        static func lidar(in dimensions: [PartDimension]) -> Size? {
            func newest(_ prompt: DimensionPrompt) -> DimensionReading? {
                dimensions.filter { $0.prompt == prompt.id }
                    .flatMap(\.readings)
                    .filter { $0.source == .lidar }
                    .max { $0.taken < $1.taken }
            }
            guard let w = newest(.width), let d = newest(.depth), let h = newest(.height) else { return nil }
            let tolerances = [w, d, h].compactMap(\.toleranceMM)
            return Size(width: w.valueMM, depth: d.valueMM, height: h.valueMM,
                        toleranceMM: tolerances.isEmpty ? nil : tolerances.max())
        }
    }

    // MARK: Coverage

    /// 0…1 per side, for the ring. A walk-around not yet checked by a poses pass counts its
    /// passes: Object Capture closes a pass only once it has gone all round, so the eight sides
    /// are seen; the top needs a second, higher pass.
    func fill(_ side: PhotoCoverage.Side) -> Double {
        if let coverage { return coverage.fill(side) }
        guard case .walkAround(let walk, _) = capture, walk.passes > 0 else { return 0 }
        return side == .top ? (walk.passes >= 2 ? 1 : 0.5) : 1
    }

    /// Whether anything is known about the sides yet.
    var isChecked: Bool {
        if coverage != nil { return true }
        if case .walkAround(let walk, _) = capture { return walk.passes > 0 }
        return false
    }

    /// Something worth doing before building, the most useful first.
    enum Prompt: Equatable {
        /// A thin side: take this many more photos from it.
        case side(PhotoCoverage.Gap)
        /// A walk-around's top, seen only from one height.
        case higherPass
        /// A walk-around never turned the object over.
        case bottom
    }

    var prompts: [Prompt] {
        var prompts: [Prompt] = []
        if let gap = coverage?.gaps(limit: 1).first {
            prompts.append(.side(gap))
        } else if coverage == nil, case .walkAround(let walk, _) = capture, walk.passes == 1 {
            prompts.append(.higherPass)
        }
        if case .walkAround(let walk, _) = capture, !walk.bottomSeen { prompts.append(.bottom) }
        return prompts
    }

    /// Every side covered and, for a walk-around, the bottom seen.
    var isComplete: Bool { isChecked && prompts.isEmpty }

    // MARK: Actions

    /// The action beside Add Photos: another round of photos, or, in a walk-around still
    /// open, turning the object over (or one more pass once the bottom is seen). A walk-around
    /// that's over can't continue, so it offers neither.
    enum Next: Equatable {
        case anotherPass, scanTheBottom
    }

    var next: Next? {
        switch capture {
        case .photos: .anotherPass
        case .walkAround(let walk, let live): live ? (walk.bottomSeen ? .anotherPass : .scanTheBottom) : nil
        }
    }

    /// Where Another Pass should start: the thinnest side, when there is one.
    var anotherPassPrompt: PhotoCoverage.Gap? { coverage?.gaps(limit: 1).first }

    /// Where Add Photos takes them.
    enum PhotoSource: Equatable {
        case camera, library, files
    }

    // MARK: Words

    var headline: LocalizedStringResource {
        switch prompts.first {
        case .side(let gap): ScanReviewText.thin(gap.side)
        case .higherPass: "The top is thin"
        case .bottom: "The bottom hasn’t been seen"
        case nil: isChecked ? "Every side is covered" : "Coverage not checked yet"
        }
    }

    /// The line under the headline: what to do about each prompt.
    var details: [LocalizedStringResource] {
        prompts.enumerated().map { index, prompt in
            switch prompt {
            case .side(let gap): ScanReviewText.takeMore(gap)
            case .higherPass: "Another pass from higher up sees it."
            case .bottom: index == 0 ? "Turn it over and scan it again." : "The bottom hasn’t been seen."
            }
        }
    }

    /// A resource as plain text with its grammar applied: `String(localized:)` leaves
    /// automatic grammar agreement (`^[3 more](inflect: true)`) as written; `AttributedString`
    /// applies it.
    static func plain(_ resource: LocalizedStringResource) -> String {
        String(AttributedString(localized: resource).characters)
    }

    /// The details as one line: "Take 3 more from the back. The bottom hasn't been seen."
    var detailText: String { details.map(Self.plain).joined(separator: " ") }

    /// "≈ 160 × 70 × 95 mm"
    static func sizeText(_ size: Size, locale: Locale = .current) -> String {
        let style = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(0)).locale(locale)
        let numbers = [size.width, size.depth, size.height].map { $0.formatted(style) }.joined(separator: " × ")
        return "≈ \(numbers) mm"
    }

    /// "LiDAR ±8 mm"
    static func sizeSource(_ size: Size, locale: Locale = .current) -> String {
        ReadingText.source(DimensionReading(valueMM: 0, source: .lidar, toleranceMM: size.toleranceMM), locale: locale)
    }
}

/// Words for sides in the review.
enum ScanReviewText {
    static func thin(_ side: PhotoCoverage.Side) -> LocalizedStringResource {
        switch side {
        case .front: "Front is thin"
        case .frontLeft: "Front left is thin"
        case .left: "Left is thin"
        case .backLeft: "Back left is thin"
        case .back: "Back is thin"
        case .backRight: "Back right is thin"
        case .right: "Right is thin"
        case .frontRight: "Front right is thin"
        case .top: "The top is thin"
        }
    }

    static func takeMore(_ gap: PhotoCoverage.Gap) -> LocalizedStringResource {
        switch gap.side {
        case .front: "Take ^[\(gap.missing) more](inflect: true) from the front."
        case .frontLeft: "Take ^[\(gap.missing) more](inflect: true) from the front left."
        case .left: "Take ^[\(gap.missing) more](inflect: true) from the left."
        case .backLeft: "Take ^[\(gap.missing) more](inflect: true) from the back left."
        case .back: "Take ^[\(gap.missing) more](inflect: true) from the back."
        case .backRight: "Take ^[\(gap.missing) more](inflect: true) from the back right."
        case .right: "Take ^[\(gap.missing) more](inflect: true) from the right."
        case .frontRight: "Take ^[\(gap.missing) more](inflect: true) from the front right."
        case .top: "Take ^[\(gap.missing) more](inflect: true) from above."
        }
    }
}
