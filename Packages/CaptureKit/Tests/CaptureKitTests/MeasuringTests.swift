// SPDX-License-Identifier: MPL-2.0
import simd
import Testing
@testable import CaptureKit

@Suite("Measuring with LiDAR")
struct MeasuringTests {
    // A 1920×1440 image with a 1500 px focal length, the principal point in the middle.
    let intrinsics = simd_float3x3(columns: ([1500, 0, 0], [0, 1500, 0], [960, 720, 1]))

    @Test func theImageCenterIsStraightAhead() {
        let p = Measuring.unproject(pixel: [960, 720], depth: 0.5, intrinsics: intrinsics, cameraTransform: matrix_identity_float4x4)
        #expect(simd_distance(p, [0, 0, -0.5]) < 1e-6)
    }

    @Test func pixelsRightAndDownAreRightAndBelowTheCamera() {
        let p = Measuring.unproject(pixel: [960 + 300, 720 + 150], depth: 1, intrinsics: intrinsics, cameraTransform: matrix_identity_float4x4)
        #expect(abs(p.x - 0.2) < 1e-6)
        #expect(abs(p.y + 0.1) < 1e-6)
        #expect(abs(p.z + 1) < 1e-6)
    }

    @Test func theCameraTransformMovesThePoint() {
        var transform = matrix_identity_float4x4
        transform.columns.3 = [1, 2, 3, 1]
        let p = Measuring.unproject(pixel: [960, 720], depth: 0.5, intrinsics: intrinsics, cameraTransform: transform)
        #expect(simd_distance(p, [1, 2, 2.5]) < 1e-6)
    }

    @Test func aMeasurementIsInMillimetersToOneDecimal() {
        let a = DepthPoint(world: [0, 0, -0.3], cameraDistance: 0.3, confidence: .high)
        let b = DepthPoint(world: [0.04213, 0, -0.3], cameraDistance: 0.3, confidence: .high)
        let m = LiDARMeasurement(a, b)
        #expect(m.valueMM == 42.1)
        #expect(m.toleranceMM == 8)  // 5 + 1 % of 300 mm
    }

    @Test func lowConfidenceDoublesTheTolerance() {
        #expect(Measuring.lidarToleranceMM(cameraDistance: 0.3, confidence: .high) == 8)
        #expect(Measuring.lidarToleranceMM(cameraDistance: 0.3, confidence: .medium) == 16)
        #expect(Measuring.lidarToleranceMM(cameraDistance: 1.0, confidence: .high) == 15)
    }

    @Test func aToleranceOverAFifthOfTheValueIsTooUncertain() {
        #expect(Measuring.isTooUncertain(valueMM: 23.7, toleranceMM: 10))
        #expect(!Measuring.isTooUncertain(valueMM: 120, toleranceMM: 10))
        #expect(!Measuring.isTooUncertain(valueMM: 50, toleranceMM: 10))
        #expect(!Measuring.isTooUncertain(valueMM: 25, toleranceMM: nil))
    }
}

@Suite("Capture conditions")
struct CaptureConditionsTests {
    @Test func coverageCountsDirectionsAroundTheCenter() {
        var coverage = AngleCoverage(center: [0, 0, 0])
        coverage.add(cameraPosition: [1, 0.3, 0])
        coverage.add(cameraPosition: [1, 0.5, 0.01])  // same direction, higher up
        coverage.add(cameraPosition: [-1, 0, 0])
        coverage.add(cameraPosition: [0, 0, -1])
        coverage.add(cameraPosition: [0, 1, 0])  // straight above: no direction
        #expect(coverage.sectors.count == 3)
        #expect(coverage.fraction == 0.25)
    }

    @Test func noCenterNoCoverage() {
        var coverage = AngleCoverage()
        coverage.add(cameraPosition: [1, 0, 0])
        #expect(coverage.sectors.isEmpty)
    }

    @Test func lightLevels() {
        #expect(LightLevel(ambientIntensity: 1000) == .good)
        #expect(LightLevel(ambientIntensity: 400) == .dim)
        #expect(LightLevel(ambientIntensity: 100) == .dark)
        #expect(LightLevel(isoFraction: 0.1) == .good)
        #expect(LightLevel(isoFraction: 0.8) == .dark)
    }

    @Test func hintsInOrderOfImportance() {
        var coverage = AngleCoverage(center: [0, 0, 0])
        coverage.add(cameraPosition: [1, 0, 0])
        let conditions = CaptureConditions(light: .dark, centerDistance: 0.1, tracking: .limited, coverage: coverage, photoCount: 1)
        #expect(conditions.hints == [.moreLight, .moveBack, .holdSteady, .moreAngles(missing: 5)])
    }

    @Test func allWellMeansNoHints() {
        #expect(CaptureConditions(light: .good, centerDistance: 0.4, tracking: .normal).hints.isEmpty)
        #expect(CaptureConditions(light: .dim, centerDistance: 2, tracking: .normal).hints == [.moveCloser])
    }
}
