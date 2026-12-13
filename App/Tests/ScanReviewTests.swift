// SPDX-License-Identifier: AGPL-3.0-only
import CaptureKit
import Foundation
import ProjectFormat
import SwiftUI
import Testing
@testable import Forge

/// The review before building a model (create-camera plan E7): what it says and offers.
@Suite("Scan review") @MainActor struct ScanReviewTests {
    /// Cameras on a ring around the origin at the given angles (degrees, the first is the front).
    static func cameras(_ degrees: [Double], height: Double = 0.08) -> [SIMD3<Double>] {
        degrees.map { d in
            let a = d * .pi / 180
            return SIMD3(0.3 * cos(a), height, 0.3 * sin(a))
        }
    }

    /// Three photos per side all round, and four from above.
    static var allRound: PhotoCoverage {
        let ring = stride(from: 0.0, to: 360, by: 15).map { $0 }
        let top = (0..<4).map { SIMD3(0.05 * cos(Double($0)), 0.5, 0.05 * sin(Double($0))) }
        return PhotoCoverage(cameras: cameras(ring) + top, center: .zero)
    }

    /// Overall width, depth and height from LiDAR, as E-AR's *Use* adds them: 160 × 70 × 95 mm.
    static func lidarSize(taken: Date) -> [PartDimension] {
        [(DimensionPrompt.width, 160.0, 6.0), (.depth, 70, 5), (.height, 95, 8)].map { prompt, mm, tolerance in
            PartDimension(label: prompt.label, prompt: prompt.id,
                          readings: [DimensionReading(valueMM: mm, source: .lidar, toleranceMM: tolerance, taken: taken)])
        }
    }

    @Test("A photo scan's thinnest side is the headline, with how many more to take")
    func thinSide() {
        // The front half only, every 15°: the back is empty, the top too.
        let coverage = PhotoCoverage(cameras: Self.cameras([0] + stride(from: -90.0, through: 90, by: 15).map { $0 }), center: .zero)
        let review = ScanReview(capture: .photos(count: 14), coverage: coverage)
        guard case .side(let gap) = review.prompts.first else {
            Issue.record("expected a thin side first, got \(review.prompts)")
            return
        }
        #expect(gap.missing == 4 || gap.missing == 3)
        #expect(review.prompts.count == 1)
        #expect(review.anotherPassPrompt == gap)
        #expect(String(localized: review.headline) == String(localized: ScanReviewText.thin(gap.side)))
        #expect(review.details.count == 1)
        #expect(review.next == .anotherPass)
        #expect(!review.isComplete)
    }

    @Test("The prompt names the side and the count: Take 3 more from the back")
    func promptWords() {
        let words = ScanReview.plain(ScanReviewText.takeMore(PhotoCoverage.Gap(side: .back, missing: 3)))
        #expect(words == "Take 3 more from the back.")
        let one = ScanReview.plain(ScanReviewText.takeMore(PhotoCoverage.Gap(side: .backLeft, missing: 1)))
        #expect(one == "Take 1 more from the back left.")
    }

    @Test("Every side covered: no prompt, and the ring is full")
    func complete() {
        let review = ScanReview(capture: .photos(count: 28), coverage: Self.allRound)
        #expect(review.prompts.isEmpty)
        #expect(review.isComplete)
        #expect(PhotoCoverage.Side.allCases.allSatisfy { review.fill($0) == 1 })
        #expect(String(localized: review.headline) == "Every side is covered")
        #expect(review.anotherPassPrompt == nil)
    }

    @Test("Photos not placed yet: nothing claimed, the ring empty, Another Pass still offered")
    func unchecked() {
        let review = ScanReview(capture: .photos(count: 31))
        #expect(!review.isChecked)
        #expect(review.prompts.isEmpty)
        #expect(!review.isComplete)
        #expect(review.fill(.back) == 0)
        #expect(String(localized: review.headline) == "Coverage not checked yet")
        #expect(review.next == .anotherPass)
    }

    @Test("After one walk-around pass: the sides are seen, the top is thin, the bottom unseen; Scan the Bottom")
    func walkAroundFirstPass() {
        let review = ScanReview(capture: .walkAround(.init(photos: 60, passes: 1, bottomSeen: false), live: true))
        #expect(review.isChecked)
        #expect(review.fill(.back) == 1)
        #expect(review.fill(.top) == 0.5)
        #expect(review.prompts == [.higherPass, .bottom])
        #expect(String(localized: review.headline) == "The top is thin")
        #expect(review.detailText == "Another pass from higher up sees it. The bottom hasn’t been seen.")
        #expect(review.next == .scanTheBottom)
    }

    @Test("Two passes, not flipped: only the bottom is left")
    func walkAroundBottomOnly() {
        let review = ScanReview(capture: .walkAround(.init(photos: 110, passes: 2, bottomSeen: false), live: true))
        #expect(review.prompts == [.bottom])
        #expect(String(localized: review.headline) == "The bottom hasn’t been seen")
        #expect(review.details.map { String(localized: $0) } == ["Turn it over and scan it again."])
        #expect(review.next == .scanTheBottom)
    }

    @Test("Bottom seen: complete, and the second action is one more pass")
    func walkAroundFlipped() {
        let review = ScanReview(capture: .walkAround(.init(photos: 150, passes: 2, bottomSeen: true), live: true))
        #expect(review.isComplete)
        #expect(review.next == .anotherPass)
    }

    @Test("A walk-around that's over offers no second action; the poses pass decides its sides")
    func walkAroundOver() {
        let coverage = PhotoCoverage(cameras: Self.cameras([0] + stride(from: -90.0, through: 90, by: 15).map { $0 }), center: .zero)
        let review = ScanReview(capture: .walkAround(.init(photos: 14, passes: 1, bottomSeen: false), live: false), coverage: coverage)
        #expect(review.next == nil)
        guard case .side = review.prompts.first else {
            Issue.record("expected the thin side from the poses pass, got \(review.prompts)")
            return
        }
        #expect(review.prompts.last == .bottom)
        #expect(!review.prompts.contains(.higherPass))
    }

    @Test("The LiDAR size needs all three readings; it takes the newest of each and the widest tolerance")
    func lidarSize() {
        let old = Date(timeIntervalSince1970: 0), new = Date(timeIntervalSince1970: 100)
        var dimensions = Self.lidarSize(taken: old)
        dimensions[0].readings.append(DimensionReading(valueMM: 158, source: .lidar, toleranceMM: 4, taken: new))
        dimensions[0].readings.append(DimensionReading(valueMM: 150, source: .typed, taken: new))
        let size = ScanReview.Size.lidar(in: dimensions)
        #expect(size == ScanReview.Size(width: 158, depth: 70, height: 95, toleranceMM: 8))
        #expect(ScanReview.Size.lidar(in: Array(dimensions.prefix(2))) == nil)
        // A typed height alone isn't a LiDAR size.
        var typed = dimensions
        typed[2].readings = [DimensionReading(valueMM: 95, source: .typed)]
        #expect(ScanReview.Size.lidar(in: typed) == nil)
        let english = Locale(identifier: "en_US")
        #expect(ScanReview.sizeText(ScanReview.Size(width: 160, depth: 70, height: 95, toleranceMM: 8), locale: english) == "≈ 160 × 70 × 95 mm")
        #expect(ScanReview.sizeSource(ScanReview.Size(width: 160, depth: 70, height: 95, toleranceMM: 8), locale: english) == "LiDAR ±8 mm")
    }
}
