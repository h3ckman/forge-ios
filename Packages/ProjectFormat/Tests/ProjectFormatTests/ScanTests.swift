// SPDX-License-Identifier: MPL-2.0
import Foundation
import Testing
@testable import ProjectFormat

@Suite("Scan files")
struct ScanTests {
    @Test("The next iteration folder is the first free vN")
    func nextIteration() {
        #expect(ProjectLayout.nextIterationFolder { _ in false } == "v1")
        let taken: Set = ["v1", "v2", "v4"]
        #expect(ProjectLayout.nextIterationFolder { taken.contains($0) } == "v3")
        #expect(ProjectScanner.isIterationName(ProjectLayout.nextIterationFolder { _ in false }))
    }

    @Test("A Mac reconstruction request round-trips with its schema's keys")
    func request() throws {
        let request = ReconstructionRequest(requested: Date(timeIntervalSince1970: 1_797_000_000), detail: .raw,
                                            images: ProjectLayout.objectCaptureImagesFolder, checkpoint: ProjectLayout.objectCaptureCheckpointFolder)
        let data = try JSONEncoder.forge.encode(request)
        let object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(Set(object.keys) == ["format", "requested", "detail", "images", "checkpoint", "output"])
        #expect(object["detail"] as? String == "raw")
        #expect(object["output"] as? String == "model_raw.usdz")
        #expect(try JSONDecoder.forge.decode(ReconstructionRequest.self, from: data) == request)
    }
}

@Test("The spec's request example decodes")
func requestExampleDecodes() throws {
    let example = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("spec/examples/reconstruction-request.json")
    let request = try JSONDecoder.forge.decode(ReconstructionRequest.self, from: Data(contentsOf: example))
    #expect(request.detail == .raw && request.images == "images" && request.output == ProjectLayout.macModelFile)
}
