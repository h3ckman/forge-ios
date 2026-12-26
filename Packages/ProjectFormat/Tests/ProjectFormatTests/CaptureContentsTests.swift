// SPDX-License-Identifier: MPL-2.0
import Foundation
import Testing
@testable import ProjectFormat

@Suite("What reading and writing a capture keeps (forge-ios#473)")
struct CaptureContentsTests {
    private func capture(_ more: String = "", photo: String = "", reading: String = "") -> Data {
        Data("""
        {"format": 1, "id": "5E0B1A9F-2C3D-4E4F-9A50-61728394A5B6", "created": "2026-12-10T15:32:00Z", "description": "A hook",
         "photos": [{"file": "photos/photo-001.heic", "taken": "2026-12-10T15:32:40Z"\(photo)}],
         "dimensions": [{"id": "6F1C2B0A-3D4E-4F50-8A61-72839405A6B7", "label": "Rail", "readings": [
           {"id": "0b1c2d3e-4f50-4a61-8b72-93a4b5c6d7e8", "source": "typed", "taken": "2026-12-10T15:33:10Z", "valueMM": 27.3\(reading)}]}]
         \(more)}
        """.utf8)
    }

    @Test func aShapePickedByThePersonIsWrittenAndRead() throws {
        let record = CaptureRecord(created: Date(timeIntervalSince1970: 1_796_916_720), description: "A box", partShape: "block")
        let data = try JSONEncoder.forge.encode(record)
        #expect(try JSONDecoder.forge.decode(CaptureRecord.self, from: data) == record)
        let json = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(json["partShape"] as? String == "block")
        // Without one the key isn't written, as before.
        let plain = try JSONSerialization.jsonObject(with: JSONEncoder.forge.encode(CaptureRecord(description: "A box"))) as? [String: Any]
        #expect(plain?["partShape"] == nil)
    }

    @Test func everythingTheSchemaNamesIsKept() throws {
        let example = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("spec/examples/capture.json")
        #expect(try CaptureRecord.keepsAll(of: Data(contentsOf: example)))
        #expect(try CaptureRecord.keepsAll(of: capture()))
    }

    /// The old modes read as a goal, `null` is no value, and `embedded: false` is the default.
    @Test(arguments: [#", "mode": "hybrid""#, #", "goal": null"#])
    func whatReadsAsSomethingElseIsKept(_ more: String) throws {
        #expect(try CaptureRecord.keepsAll(of: capture(more)))
        #expect(try CaptureRecord.keepsAll(of: capture(photo: #", "depth": {"embedded": false, "file": "depth/a.png", "intrinsics": "depth/a.json"}"#)))
    }

    @Test func anUnknownKeyAnywhereWouldBeLost() throws {
        #expect(try !CaptureRecord.keepsAll(of: capture(#", "notes": "for the hall""#)))
        #expect(try !CaptureRecord.keepsAll(of: capture(photo: #", "lens": "macro""#)))
        #expect(try !CaptureRecord.keepsAll(of: capture(reading: #", "caliper": "Mitutoyo""#)))
    }

    @Test func eachWalkAroundHasItsOwnFolders() {
        #expect(ProjectLayout.walkAroundFolders(1) == ("images", "checkpoint"))
        #expect(ProjectLayout.walkAroundFolders(2) == ("images-2", "checkpoint-2"))
        #expect(ProjectLayout.checkpointFolder(forImages: "images") == "checkpoint")
        #expect(ProjectLayout.checkpointFolder(forImages: "images-3") == "checkpoint-3")
        #expect(ProjectLayout.checkpointFolder(forImages: "shots") == nil)
    }

    @Test func aFileNamePicksTheFirstFreeOne() {
        #expect(ProjectLayout.freeFileName("request.json") { _ in false } == "request.json")
        #expect(ProjectLayout.freeFileName("request.json") { ["request.json", "request-2.json"].contains($0) } == "request-3.json")
    }
}
