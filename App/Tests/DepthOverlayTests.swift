// SPDX-License-Identifier: AGPL-3.0-only
import CaptureKit
import CoreGraphics
import Foundation
import ProjectFormat
import Testing
@testable import Forge

/// *Use* on the object in focus and its size line (docs/plans/create-camera.md, E2).
@Suite("Create: the object in focus") @MainActor
struct DepthOverlayAppTests {
    static let size = ObjectSize(widthMM: 84.2, depthMM: 44.6, heightMM: 77.9, toleranceMM: 8)

    @Test func theSizeLine() {
        let locale = Locale(identifier: "en_US")
        #expect(ObjectSizeText.line(Self.size, locale: locale) == "≈ 84 × 45 × 78 mm · LiDAR ±8")
    }

    @Test func useAddsThreeLiDARReadingsToTheirPrompts() throws {
        let session = CaptureSession()
        session.use(Self.size)
        let dimensions = session.record.dimensions
        #expect(dimensions.map(\.prompt) == ["width", "depth", "height"])
        #expect(dimensions.map(\.label) == [DimensionPrompt.width.label, DimensionPrompt.depth.label, DimensionPrompt.height.label])
        for (dimension, value) in zip(dimensions, [84.2, 44.6, 77.9]) {
            let reading = try #require(dimension.readings.first)
            #expect(reading.source == .lidar && reading.toleranceMM == 8 && reading.valueMM == value && !reading.ai)
        }
        // The overall size is answered (8 mm is within a fifth of each): no more width, depth or height prompts.
        #expect(!session.prompts.contains { ["width", "depth", "height"].contains($0.id) })
    }

    @Test func handMeasurementsOutrankTheBox() throws {
        let session = CaptureSession()
        session.addTyped(83.5, label: DimensionPrompt.width.label, prompt: .width)
        session.use(Self.size)
        let width = try #require(session.record.dimensions.first { $0.prompt == "width" })
        #expect(width.readings.count == 2)
        #expect(width.best?.source == .typed && width.best?.valueMM == 83.5)
    }

    @Test func aSmallObjectsReadingsAreMarkedTooUncertain() throws {
        let session = CaptureSession()
        session.use(ObjectSize(widthMM: 30, depthMM: 22, heightMM: 18, toleranceMM: 8))
        let readings = session.record.dimensions.compactMap(\.readings.first)
        #expect(readings.allSatisfy(ReadingText.isTooUncertain))
        // Still wanted, so the prompts ask for a typed value.
        #expect(session.prompts.contains { $0.id == "width" })
    }

    @Test func theSizeLineStaysInsideTheView() {
        let size = CGSize(width: 393, height: 852)
        let inside = ObjectInFocusLayer.labelPosition(CGPoint(x: 5, y: 900), in: size)
        #expect(inside.x >= 140 && inside.y <= size.height - 200)
        let middle = ObjectInFocusLayer.labelPosition(CGPoint(x: 200, y: 400), in: size)
        #expect(middle == CGPoint(x: 200, y: 430))
    }
}
