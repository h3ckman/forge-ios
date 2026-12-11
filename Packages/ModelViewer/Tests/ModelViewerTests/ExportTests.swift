// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Testing
@testable import ModelViewer

@Suite("Export") struct ExportTests {
    @Test func binarySTLReadsBackTheSameTriangles() throws {
        let cube = TriangleMesh.box(size: [20, 20, 20])
        let data = MeshExport.binarySTL(cube)
        #expect(data.count == 84 + 50 * cube.triangleCount)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("export-\(UUID().uuidString).stl")
        try data.write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        let read = try MeshImport.read(contentsOf: url)
        #expect(read.count == 1)
        #expect(read[0].mesh.triangleCount == cube.triangleCount)
        #expect(abs(read[0].mesh.volume - 8000) < 0.5)
    }

    @Test func placedMeshBakesEachObjectsTransform() {
        var plate = Plate()
        plate.objects = [
            PlateObject(name: "A", mesh: .box(size: [10, 10, 10]),
                        transform: ObjectTransform(position: [50, 60, 5], scale: [2, 2, 2])),
        ]
        let placed = MeshExport.placedMesh(of: plate)
        #expect(abs(placed.bounds.min.x - 40) < 1e-4)
        #expect(abs(placed.bounds.max.y - 70) < 1e-4)
        #expect(abs(placed.bounds.size.z - 20) < 1e-4)
    }
}
