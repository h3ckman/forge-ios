// SPDX-License-Identifier: MPL-2.0
import Foundation
import Testing
@testable import CaptureKit

@Suite("Photo coverage")
struct PhotoCoverageTests {
    /// A camera `degrees` round from the first one (counter-clockwise from above), at
    /// `elevation` degrees, 30 cm from the object.
    static func camera(_ degrees: Double, elevation: Double = 15) -> SIMD3<Double> {
        let a = degrees * .pi / 180, e = elevation * .pi / 180
        return SIMD3(0.3 * cos(e) * cos(a), 0.3 * sin(e), 0.3 * cos(e) * sin(a))
    }

    @Test("A full ring every 15° with some from above covers everything")
    func fullRing() {
        let ring = stride(from: 0.0, to: 360, by: 15).map { Self.camera($0) }
        let top = (0..<4).map { Self.camera(Double($0) * 90, elevation: 70) }
        let coverage = PhotoCoverage(cameras: ring + top, center: .zero)
        #expect(coverage.isComplete)
        #expect(coverage.count(.front) == 3 && coverage.count(.top) == 4)
    }

    @Test("Only the front half: the back and the top are the gaps, emptiest first")
    func frontHalf() {
        let cameras = stride(from: -60.0, through: 60, by: 10).map { Self.camera($0) }
        let coverage = PhotoCoverage(cameras: [Self.camera(0)] + cameras, center: .zero)
        let gaps = coverage.gaps(limit: 9)
        #expect(gaps.contains(PhotoCoverage.Gap(side: .back, missing: 3)))
        #expect(gaps.contains(PhotoCoverage.Gap(side: .top, missing: 4)))
        #expect(!gaps.contains { $0.side == .front })
        #expect(coverage.gaps().first?.side == .top)
    }

    @Test("Left is the first camera's left")
    func leftIsLeft() {
        // Facing the object from +X (first camera), the camera's left is towards +Z.
        let coverage = PhotoCoverage(cameras: [Self.camera(0), Self.camera(90), Self.camera(-90)], center: .zero)
        #expect(coverage.count(.left) == 1 && coverage.count(.right) == 1 && coverage.count(.front) == 1)
        let first = Self.camera(0), leftCamera = Self.camera(90)
        let forward = -first, up = SIMD3<Double>(0, 1, 0)
        let leftVector = SIMD3(up.y * forward.z - up.z * forward.y, up.z * forward.x - up.x * forward.z, up.x * forward.y - up.y * forward.x)
        #expect((leftCamera.x * leftVector.x + leftCamera.z * leftVector.z) > 0)
    }

    @Test("Photo counts against Apple's guidance")
    func recommendation() {
        #expect(PhotoRecommendation.level(for: 12) == .tooFew(missing: 8))
        #expect(PhotoRecommendation.level(for: 20) == .enough)
        #expect(PhotoRecommendation.level(for: 60) == .good)
        #expect(PhotoRecommendation.level(for: 120) == .detailed)
    }
}
