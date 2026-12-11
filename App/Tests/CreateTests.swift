// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Testing
import ProjectFormat
import ProjectStore
@testable import Forge

@Suite("Create: capture session and prompts (forge D-45)") @MainActor
struct CreateTests {
    let posix = Locale(identifier: "en_US_POSIX")

    @Test func promptsFollowTheDescription() {
        let hook = DimensionPrompt.suggested(for: "A hook for a rail", answered: [])
        #expect(hook.first == .holdsWidth)
        let box = DimensionPrompt.suggested(for: "a box with a lid", answered: [])
        #expect(box.first == .insideSize)
        let plain = DimensionPrompt.suggested(for: "something", answered: [])
        #expect(plain == [.width, .depth, .height])
        let answered = DimensionPrompt.suggested(for: "something", answered: ["width", "depth"])
        #expect(answered == [.height])
        #expect(DimensionPrompt.suggested(for: "a wall bracket with screw holes", answered: [], limit: 10).count == 6)
    }

    @Test func readingsSayWhereTheyCameFrom() {
        #expect(ReadingText.source(DimensionReading(valueMM: 42, source: .typed), locale: posix) == "measured")
        #expect(ReadingText.source(DimensionReading(valueMM: 42, source: .lidar, toleranceMM: 8), locale: posix) == "LiDAR ±8 mm")
        #expect(ReadingText.source(DimensionReading(valueMM: 42, source: .scan, toleranceMM: 1.5), locale: posix) == "scan ±1.5 mm")
        #expect(ReadingText.source(DimensionReading(valueMM: 42, source: .aiInferred), locale: posix) == "AI-inferred")
        #expect(ReadingText.value(42, locale: posix) == "42.0 mm")
    }

    @Test func readingsJoinTheirDimension() {
        let session = CaptureSession()
        session.pendingMeasurement = .init(valueMM: 27, toleranceMM: 9)
        session.commitPending(label: "", prompt: .holdsWidth)
        session.addTyped(25.2, label: "", prompt: .holdsWidth)
        session.addTyped(40, label: "Lip")
        session.addTyped(41, label: "lip")
        #expect(session.record.dimensions.count == 2)
        #expect(session.record.dimensions[0].best?.valueMM == 25.2)
        #expect(session.record.dimensions[0].best?.source == .typed)
        #expect(session.record.dimensions[1].readings.count == 2)
        #expect(session.pendingMeasurement == nil)
        #expect(!session.prompts.contains(.holdsWidth))
    }

    /// 23.7 mm ±10 mm can't tell a fit from a miss: it's kept, flagged, and still wanted.
    @Test func aReadingTooUncertainToUseLeavesItsDimensionWanted() throws {
        let session = CaptureSession()
        session.pendingMeasurement = .init(valueMM: 23.7, toleranceMM: 10)
        session.commitPending(label: "", prompt: .width)
        let reading = try #require(session.record.dimensions.first?.best)
        #expect(ReadingText.isTooUncertain(reading))
        #expect(session.prompts.contains(.width))
        session.addTyped(24.1, label: "", prompt: .width)
        #expect(!session.prompts.contains(.width))
        #expect(!ReadingText.isTooUncertain(DimensionReading(valueMM: 120, source: .lidar, toleranceMM: 10)))
    }

    @Test func millimeterFieldsTakeEitherDecimalSeparator() {
        #expect(MillimeterField.parse("25.4") == 25.4)
        #expect(MillimeterField.parse(" 25,4 ") == 25.4)
        #expect(MillimeterField.parse("0") == nil)
        #expect(MillimeterField.parse("-3") == nil)
        #expect(MillimeterField.parse("abc") == nil)
    }

    @Test func savingMakesAProjectWithItsCapture() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("create-\(UUID().uuidString)")
        let session = CaptureSession.sample()
        try session.addPhoto(Data([0xFF, 0xD8, 0xFF]))
        let project = try await session.save(to: .onThisDevice(root))

        #expect(project.lastPathComponent == "A hook for a 25 mm rail that holds a")
        let capture = project.appendingPathComponent("captures/2026-12-10T1532")
        let record = try JSONDecoder.forge.decode(CaptureRecord.self, from: Data(contentsOf: capture.appendingPathComponent("capture.json")))
        #expect(record.dimensions.count == 3)
        #expect(record.photos.map(\.file) == ["photos/photo-001.heic"])
        #expect(FileManager.default.fileExists(atPath: capture.appendingPathComponent("photos/photo-001.heic").path))
        let forgeFile = try JSONDecoder.forge.decode(ForgeProjectFile.self, from: Data(contentsOf: project.appendingPathComponent("forge.json")))
        #expect(forgeFile.captures == ["captures/2026-12-10T1532"])
        #expect(!FileManager.default.fileExists(atPath: session.staging.path))

        let library = try ProjectScanner.scan(root: root)
        #expect(library.projects.map(\.name) == [project.lastPathComponent])
    }

    @Test func theAIControlFollowsTheModeAndTheTier() {
        let none = CaptureSession(tier: .none)
        #expect(none.mode == .hybrid)
        none.mode = .describe
        #expect(none.aiAssistance == .off)
        none.aiAssistance = .lead
        #expect(none.aiAssistance == .off)

        let onDevice = CaptureSession(tier: .onDevice)
        #expect(onDevice.aiAssistance == .help)          // Hybrid's default
        onDevice.mode = .measure
        #expect(onDevice.aiAssistance == .off)           // Measure's default
        onDevice.aiAssistance = .help
        onDevice.mode = .describe
        #expect(onDevice.aiAssistance == .help)          // Lead, capped
        onDevice.mode = .measure
        #expect(onDevice.aiAssistance == .help)          // the choice stays with its mode

        let cloud = CaptureSession(tier: .cloud)
        cloud.mode = .describe
        #expect(cloud.aiAssistance == .lead)
    }

    @Test func aiReadingsSayAI() {
        let corrected = DimensionReading(valueMM: 41, source: .lidar, toleranceMM: 2, ai: true)
        #expect(ReadingText.full(corrected, locale: posix) == "41.0 mm, LiDAR ±2 mm, AI-corrected")
        #expect(ReadingText.full(DimensionReading(valueMM: 6, source: .aiInferred), locale: posix) == "6.0 mm, AI-inferred")
    }

    @Test func theModeIsSavedWithTheCapture() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("create-\(UUID().uuidString)")
        let session = CaptureSession.sample()
        session.mode = .measure
        let project = try await session.save(to: .onThisDevice(root))
        let record = try JSONDecoder.forge.decode(CaptureRecord.self, from: Data(contentsOf: project.appendingPathComponent("captures/2026-12-10T1532/capture.json")))
        #expect(record.mode == .measure)
        #expect(record.aiAssistance == .off)
    }
}
