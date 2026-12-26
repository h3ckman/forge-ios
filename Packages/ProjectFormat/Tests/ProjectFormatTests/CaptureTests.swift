// SPDX-License-Identifier: MPL-2.0
import Foundation
import Testing
@testable import ProjectFormat

@Suite("Capture records and fused dimensions (forge D-45)")
struct CaptureTests {
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func aTypedReadingOutranksLiDARWhicheverCameFirst() {
        let lidar = DimensionReading(valueMM: 27, source: .lidar, toleranceMM: 9, taken: t0.addingTimeInterval(60))
        let typed = DimensionReading(valueMM: 25.2, source: .typed, taken: t0)
        let dimension = PartDimension(label: "Rail", readings: [lidar, typed])
        #expect(dimension.best == typed)
    }

    @Test func theLatestTypedReadingIsACorrection() {
        let first = DimensionReading(valueMM: 25.2, source: .typed, taken: t0)
        let second = DimensionReading(valueMM: 25.4, source: .typed, taken: t0.addingTimeInterval(5))
        #expect(PartDimension(label: "Rail", readings: [second, first]).best == second)
    }

    @Test func amongSensorsTheTighterToleranceWins() {
        let loose = DimensionReading(valueMM: 40, source: .lidar, toleranceMM: 9, taken: t0.addingTimeInterval(10))
        let tight = DimensionReading(valueMM: 41, source: .scan, toleranceMM: 2, taken: t0)
        let unknown = DimensionReading(valueMM: 39, source: .lidar, toleranceMM: nil, taken: t0.addingTimeInterval(20))
        #expect(PartDimension(label: "Width", readings: [loose, tight, unknown]).best == tight)
    }

    @Test func inferredNeverOutranksAMeasurement() {
        let ai = DimensionReading(valueMM: 30, source: .aiInferred, taken: t0.addingTimeInterval(100))
        let lidar = DimensionReading(valueMM: 31, source: .lidar, toleranceMM: 20, taken: t0)
        #expect(PartDimension(label: "Width", readings: [ai, lidar]).best == lidar)
        #expect(PartDimension(label: "Width", readings: [ai]).best == ai)
        #expect(PartDimension(label: "Width").best == nil)
    }

    @Test func recordsRoundTripThroughJSON() throws {
        let record = CaptureRecord(
            created: t0,
            description: "A hook",
            photos: [CapturePhoto(file: ProjectLayout.photoFile(index: 1), taken: t0)],
            objectCaptureImages: "images",
            dimensions: [PartDimension(label: "Rail", prompt: "holdsWidth", readings: [DimensionReading(valueMM: 25.2, source: .typed, taken: t0)])]
        )
        let data = try JSONEncoder.forge.encode(record)
        #expect(try JSONDecoder.forge.decode(CaptureRecord.self, from: data) == record)
    }

    @Test func theSpecExampleDecodes() throws {
        let example = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("spec/examples/capture.json")
        let record = try JSONDecoder.forge.decode(CaptureRecord.self, from: Data(contentsOf: example))
        #expect(record.format == CaptureRecord.currentFormat)
        #expect(record.dimensions.first?.best?.source == .typed)
        #expect(record.dimensions.first?.best?.valueMM == 25.2)
        #expect(record.dimensions.last?.best == nil)
        #expect(record.goal == .part)
        #expect(record.aiAssistance == .help)
        #expect(record.partShape == "holder")
        #expect(record.photos.first?.depth == CapturePhotoDepth(file: "depth/photo-001.png", intrinsics: "depth/photo-001.json"))
        #expect(record.photos.last?.depth == nil)
    }

    /// Depth inside a HEIC writes only `embedded`; depth beside it only the two files; none
    /// writes no `depth` at all, as before.
    @Test func photoDepthRoundTripsAndStaysOptional() throws {
        let t0 = Date(timeIntervalSince1970: 1_796_916_720)
        let photos = [
            CapturePhoto(file: "photos/photo-001.heic", taken: t0, depth: .embedded),
            CapturePhoto(file: "photos/photo-002.heic", taken: t0, depth: CapturePhotoDepth(file: "depth/photo-002.png", intrinsics: "depth/photo-002.json")),
            CapturePhoto(file: "photos/photo-003.jpg", taken: t0),
        ]
        let data = try JSONEncoder.forge.encode(photos)
        #expect(try JSONDecoder.forge.decode([CapturePhoto].self, from: data) == photos)
        let objects = try #require(try JSONSerialization.jsonObject(with: data) as? [[String: Any]])
        #expect(objects[0]["depth"] as? [String: Bool] == ["embedded": true])
        #expect((objects[1]["depth"] as? [String: Any])?["embedded"] == nil)
        #expect(objects[2]["depth"] == nil)
    }

    @Test func emptyMeansNothingWasGathered() {
        #expect(CaptureRecord(description: "  \n").isEmpty)
        #expect(CaptureRecord(dimensions: [PartDimension(label: "Width")]).isEmpty)
        #expect(!CaptureRecord(description: "A hook").isEmpty)
    }

    @Test func folderNames() {
        #expect(ProjectLayout.captureFolder(for: Date(timeIntervalSince1970: 1_796_916_720)) == "captures/2026-12-10T1532")
        #expect(ProjectLayout.photoFile(index: 7) == "photos/photo-007.heic")
        #expect(ProjectLayout.photoFile(index: 1234, fileExtension: "jpg") == "photos/photo-1234.jpg")
    }

    @Test func projectNamesComeFromTheDescription() {
        #expect(ProjectLayout.projectFolderName(from: "a hook for a 25 mm rail") == "A hook for a 25 mm rail")
        #expect(ProjectLayout.projectFolderName(from: "bracket: 2/3 size\nplease") == "Bracket 2 3 size please")
        #expect(ProjectLayout.projectFolderName(from: "a very long description of a part that keeps going on and on") == "A very long description of a part that")
        #expect(ProjectLayout.projectFolderName(from: " ..  ") == nil)
        #expect(ProjectLayout.projectFolderName(from: "") == nil)
    }

    @Test func uniqueNamesCountUp() {
        let taken: Set = ["Hook", "Hook 2"]
        #expect(ProjectLayout.uniqueName("Hook") { taken.contains($0) } == "Hook 3")
        #expect(ProjectLayout.uniqueName("Clip") { taken.contains($0) } == "Clip")
    }

    @Test func anAICorrectedSensorReadingRanksBelowAnUntouchedOne() {
        let lidar = DimensionReading(valueMM: 40, source: .lidar, toleranceMM: 9, taken: t0)
        let corrected = DimensionReading(valueMM: 41, source: .lidar, toleranceMM: 2, taken: t0.addingTimeInterval(5), ai: true)
        #expect(corrected.confidence == .inferred)
        #expect(PartDimension(label: "Width", readings: [lidar, corrected]).best == lidar)
        #expect(DimensionReading(valueMM: 3, source: .aiInferred).ai)
    }

    @Test func readingsWithoutTheAIKeyAreNotAI() throws {
        let json = #"{"id":"0B1C2D3E-4F50-4A61-8B72-93A4B5C6D7E8","source":"lidar","taken":"2026-12-10T15:33:10Z","valueMM":27}"#
        let reading = try JSONDecoder.forge.decode(DimensionReading.self, from: Data(json.utf8))
        #expect(!reading.ai)
        let round = try JSONDecoder.forge.decode(DimensionReading.self, from: JSONEncoder.forge.encode(DimensionReading(valueMM: 1, source: .scan, ai: true)))
        #expect(round.ai)
    }

    @Test func aReadingNamesTheAIThatMadeIt() throws {
        let reading = DimensionReading(valueMM: 38, source: .aiInferred, aiProvider: "Claude")
        let round = try JSONDecoder.forge.decode(DimensionReading.self, from: JSONEncoder.forge.encode(reading))
        #expect(round.aiProvider == "Claude")
        #expect(round.ai)
        #expect(DimensionReading(valueMM: 1, source: .typed, aiProvider: "Apple on device").ai)
    }

    @Test func theTierCapsTheAIControl() {
        #expect(AITier.none.clamp(.lead) == .off)
        #expect(AITier.onDevice.clamp(.lead) == .help)
        #expect(AITier.cloud.clamp(.lead) == .lead)
        #expect(AITier.cloud.clamp(.off) == .off)
    }

    /// The five modes from before the goals read as their goal: Scan stays Scan, the rest
    /// made a part. A record is written with `goal`, never `mode`.
    @Test(arguments: [("measure", CaptureGoal.part), ("describe", .part), ("hybrid", .part), ("custom", .part), ("scan", .scan)])
    func oldModesReadAsTheirGoal(_ mode: String, _ goal: CaptureGoal) throws {
        let json = """
        {"format": 1, "id": "5E0B1A9F-2C3D-4E4F-9A50-61728394A5B6", "created": "2026-12-10T15:32:00Z",
         "description": "A hook", "photos": [], "dimensions": [], "mode": "\(mode)", "aiAssistance": "lead"}
        """
        let record = try JSONDecoder.forge.decode(CaptureRecord.self, from: Data(json.utf8))
        #expect(record.goal == goal)
        #expect(record.aiAssistance == .lead)
        let written = try JSONSerialization.jsonObject(with: JSONEncoder.forge.encode(record)) as? [String: Any]
        #expect(written?["goal"] as? String == goal.rawValue)
        #expect(written?["mode"] == nil)
    }

    @Test func theGoalRoundTrips() throws {
        for goal in CaptureGoal.allCases {
            let record = CaptureRecord(created: Date(timeIntervalSince1970: 1_796_916_720), description: "A hook", goal: goal, aiAssistance: .help)
            #expect(try JSONDecoder.forge.decode(CaptureRecord.self, from: JSONEncoder.forge.encode(record)) == record)
        }
        #expect(CaptureGoal(legacyMode: "sculpt") == nil)
        #expect(throws: DecodingError.self) {
            try JSONDecoder.forge.decode(CaptureGoal.self, from: Data(#""sculpt""#.utf8))
        }
    }
}
