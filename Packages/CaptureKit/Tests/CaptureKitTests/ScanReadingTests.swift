// SPDX-License-Identifier: MPL-2.0
import Foundation
import Sampo3DFormats
import Sampo3DGeometry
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

    static func stageFile() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("scan-\(UUID().uuidString).usda")
        try Self.stage.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    @Test("Geometry, transforms and units come through, in the file's own numbers; it converts to a 20 × 60 × 40 mm box")
    func readsUSD() async throws {
        let url = try Self.stageFile()
        defer { try? FileManager.default.removeItem(at: url) }
        let model = try ScanReading.read(url)
        #expect(model.mesh.triangleCount == 12)
        let bounds = try #require(model.mesh.bounds)
        #expect(abs(bounds.min.x - 0.5) < 1e-6)  // the parent's translation, still in meters
        #expect(abs(bounds.max.y - 0.04) < 1e-6)  // Y still up: not turned
        #expect(model.units.metersPerUnit == 1 && model.units.upAxis == .y)
        let mesh = try await model.mesh.converted(from: model.units).repaired().mesh
        #expect(try mesh.health.isWatertight)
        let converted = try #require(mesh.bounds)
        let size = converted.max - converted.min
        #expect(abs(size.x - 20) < 1e-3 && abs(size.y - 60) < 1e-3 && abs(size.z - 40) < 1e-3)
        #expect(abs(Self.volume(mesh) - 48_000) < 1)
    }

    /// Enclosed volume, cubic millimeters (the divergence theorem over the triangles).
    static func volume(_ mesh: ViewportMesh) -> Double {
        mesh.parts.reduce(0) { sum, part in
            stride(from: 0, to: part.indices.count - 2, by: 3).reduce(sum) { sum, t in
                let (a, b, c) = (SIMD3<Double>(part.positions[Int(part.indices[t])]), SIMD3<Double>(part.positions[Int(part.indices[t + 1])]),
                                 SIMD3<Double>(part.positions[Int(part.indices[t + 2])]))
                let cross = SIMD3(b.y * c.z - b.z * c.y, b.z * c.x - b.x * c.z, b.x * c.y - b.y * c.x)
                return sum + (a * cross).sum() / 6
            }
        }
    }

    /// A recipe's first step converts units, so its source is read as it is: the recipe turns
    /// meters into millimeters once, not twice.
    @Test("A recipe replays on the scan as read, converting its units once")
    func recipeConvertsOnce() async throws {
        let url = try Self.stageFile()
        defer { try? FileManager.default.removeItem(at: url) }
        let model = try ScanReading.read(url)
        let recipe = MeshRecipe(
            source: .init(file: "captures/test/model.usdz", capture: "objectCapture", detail: "reduced", reconstructedOn: "device"),
            operations: [.convertUnits(model.units), .repair(RepairOptions()), .centerOnBed],
            provenance: .init(title: "Box", application: "Forge test", source: "test"))
        let replayed = try await recipe.apply(to: model.mesh)
        let bounds = try #require(replayed.bounds)
        let size = bounds.max - bounds.min
        #expect(abs(size.x - 20) < 1e-3 && abs(size.y - 60) < 1e-3 && abs(size.z - 40) < 1e-3)
        #expect(abs(bounds.min.z) < 1e-4)
    }
}
