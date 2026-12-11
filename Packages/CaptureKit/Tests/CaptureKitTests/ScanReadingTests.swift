// SPDX-License-Identifier: MPL-2.0
import Foundation
import MeshKit
import Testing
@testable import CaptureKit

@Suite("Reading a scan")
struct ScanReadingTests {
    /// A 2 × 4 × 6 cm box as a USD stage in meters, Y up, inside a transformed parent, the way
    /// Object Capture lays out its output.
    static let stage = """
    #usda 1.0
    (
        defaultPrim = "Scan"
        metersPerUnit = 1
        upAxis = "Y"
    )
    def Xform "Scan"
    {
        double3 xformOp:translate = (0.5, 0, 0)
        uniform token[] xformOpOrder = ["xformOp:translate"]
        def Mesh "Box"
        {
            int[] faceVertexCounts = [4, 4, 4, 4, 4, 4]
            int[] faceVertexIndices = [0, 3, 2, 1, 4, 5, 6, 7, 0, 1, 5, 4, 1, 2, 6, 5, 2, 3, 7, 6, 3, 0, 4, 7]
            point3f[] points = [(0, 0, 0), (0.02, 0, 0), (0.02, 0.04, 0), (0, 0.04, 0), (0, 0, 0.06), (0.02, 0, 0.06), (0.02, 0.04, 0.06), (0, 0.04, 0.06)]
        }
    }
    """

    @Test("Geometry, transforms and units come through; it converts to a 20 × 60 × 40 mm box")
    func readsUSD() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("scan-\(UUID().uuidString).usda")
        try Self.stage.write(to: url, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: url) }
        let model = try ScanReading.read(url)
        #expect(model.mesh.triangleCount == 12)
        #expect(abs(model.mesh.bounds.min.x - 0.5) < 1e-6)  // the parent's translation
        #expect(model.units.metersPerUnit == 1 && model.units.upAxis == .y)
        let mesh = model.mesh.converted(from: model.units).repaired().mesh
        #expect(mesh.health.isWatertight)
        let size = mesh.bounds.size
        #expect(abs(size.x - 20) < 1e-3 && abs(size.y - 60) < 1e-3 && abs(size.z - 40) < 1e-3)
        #expect(abs(mesh.signedVolume - 48_000) < 1)
    }
}
