// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Sampo3DFormats
import Testing
import simd
@testable import ModelViewer

private func fixture(_ name: String) throws -> URL {
    try #require(Bundle.module.url(forResource: name, withExtension: nil, subdirectory: "Fixtures"))
}

private func close(_ a: SIMD3<Double>, _ b: SIMD3<Double>, _ tol: Double = 1e-4) -> Bool {
    simd_distance(a, b) < tol
}

@Suite("Import") struct ImportTests {
    @Test func binarySTLWithSolidHeader() throws {
        let objects = try MeshImport.read(contentsOf: try fixture("tetra-binary.stl"))
        #expect(objects.count == 1)
        #expect(objects[0].name == "tetra-binary")
        #expect(objects[0].mesh.triangleCount == 4)
        #expect(close(objects[0].mesh.bounds.size, [10, 10, 10]))
        #expect(close(objects[0].mesh.bounds.center, .zero))  // centered on import
        #expect(objects[0].placement == nil)
    }

    @Test func asciiSTL() throws {
        let objects = try MeshImport.read(contentsOf: try fixture("tetra-ascii.stl"))
        #expect(objects[0].mesh.triangleCount == 4)
        #expect(close(objects[0].mesh.bounds.size, [10, 10, 10]))
    }

    @Test func objWithQuadAndNegativeIndices() throws {
        let objects = try MeshImport.read(contentsOf: try fixture("quad-pyramid.obj"))
        #expect(objects[0].mesh.triangleCount == 6)
        #expect(close(objects[0].mesh.bounds.size, [20, 20, 15]))
    }

    @Test func threeMFBuildItemsKeepPlacementAndScale() throws {
        let objects = try MeshImport.read(contentsOf: try fixture("two-cubes.3mf"))
        #expect(objects.count == 2)
        #expect(objects.map(\.name) == ["Cube", "Cube"])
        #expect(close(objects[0].mesh.bounds.size, [10, 10, 10]))
        #expect(close(try #require(objects[0].placement), [55, 65, 5]))
        #expect(close(objects[1].mesh.bounds.size, [20, 10, 10]))  // item transform scales X by 2
        #expect(close(try #require(objects[1].placement), [160, 65, 5]))
    }

    @Test func threeMFPlacedObjectsKeepTransformsApart() throws {
        let data = try Data(contentsOf: try fixture("two-cubes.3mf"))
        let placed = try MeshImport.placedObjects(in3MF: data, name: "two-cubes")
        #expect(placed.count == 2)
        // The mesh as stored, unscaled; the item's transform scales X by 2.
        #expect(close(placed[1].mesh.bounds.size, [10, 10, 10]))
        #expect(close(placed[1].mesh.transformed(by: placed[1].transform).bounds.size, [20, 10, 10]))
        let baked = try MeshImport.read(data, fileExtension: "3mf", name: "two-cubes")
        #expect(close(placed[1].mesh.transformed(by: placed[1].transform).bounds.center, try #require(baked[1].placement)))
        // Inches: the mesh in millimeters, and a transform that keeps it there.
        let inch = try MeshImport.placedObjects(in3MF: try Data(contentsOf: try fixture("inch-cube.3mf")), name: "inch")
        #expect(close(inch[0].mesh.transformed(by: inch[0].transform).bounds.size, SIMD3(repeating: 25.4), 1e-3))
    }

    @Test func threeMFUnits() throws {
        let objects = try MeshImport.read(contentsOf: try fixture("inch-cube.3mf"))
        #expect(close(objects[0].mesh.bounds.size, SIMD3(repeating: 25.4), 1e-3))
    }

    @Test func threeMFProductionExtensionComponents() throws {
        let objects = try MeshImport.read(contentsOf: try fixture("production.3mf"))
        #expect(objects.count == 1)
        #expect(objects[0].name == "Bracket")
        #expect(close(objects[0].mesh.bounds.size, [10, 10, 30]))
        #expect(close(try #require(objects[0].placement), [122.5, 122.5, 15]))
    }

    @Test func threeMFComponentsStayOneObjectWhenPlacedApart() throws {
        let placed = try MeshImport.placedObjects(in3MF: try Data(contentsOf: try fixture("production.3mf")), name: "bracket")
        #expect(placed.count == 1)
        #expect(placed[0].name == "Bracket")
        #expect(close(placed[0].mesh.transformed(by: placed[0].transform).bounds.size, [10, 10, 30]))
    }

    /// Sampo3D reads more formats than the app opens; the others stay closed (scope freeze).
    @Test(arguments: ["gltf", "glb", "ply", "usdz"])
    func formatsTheAppDoesNotOpenAreRefused(_ ext: String) {
        #expect(throws: MeshImportError.unsupportedFormat(ext)) {
            try MeshImport.read(Data(), fileExtension: ext, name: "x")
        }
    }

    @Test func aReadLimitRefusesALargerFile() throws {
        #expect {
            try MeshImport.read(contentsOf: try fixture("tetra-binary.stl"), options: ViewportReadOptions(maximumTriangleCount: 3))
        } throws: { error in
            guard case MeshImportError.tooLarge(let triangles) = error else { return false }
            return triangles > 3
        }
    }

    /// A triangle with a corner that isn't finite is dropped, as the app's own reader did;
    /// the rest of the object keeps finite bounds.
    @Test func nonFiniteTrianglesAreDropped() throws {
        var data = Data(count: 84 + 2 * 50)
        data.withUnsafeMutableBytes { raw in
            raw.storeBytes(of: UInt32(2).littleEndian, toByteOffset: 80, as: UInt32.self)
            let corners: [[Float]] = [[0, 0, 0], [10, 0, 0], [0, 10, 0], [0, 0, 0], [.nan, 0, 0], [0, 0, 5]]
            for (k, corner) in corners.enumerated() {
                let offset = 84 + (k / 3) * 50 + 12 + (k % 3) * 12
                for (axis, value) in corner.enumerated() {
                    raw.storeBytes(of: value.bitPattern.littleEndian, toByteOffset: offset + axis * 4, as: UInt32.self)
                }
            }
        }
        let objects = try MeshImport.read(data, fileExtension: "stl", name: "nan")
        #expect(objects[0].mesh.triangleCount == 1)
        #expect(close(objects[0].mesh.bounds.size, [10, 10, 0]))
    }

    @Test func rejectsUnknownAndEmpty() {
        #expect(throws: MeshImportError.unsupportedFormat("step")) {
            try MeshImport.read(Data(), fileExtension: "step", name: "x")
        }
        #expect(throws: MeshImportError.self) {
            try MeshImport.read(Data("solid x\nendsolid x\n".utf8), fileExtension: "stl", name: "x")
        }
        #expect(throws: MeshImportError.self) {
            try MeshImport.read(Data("not a zip".utf8), fileExtension: "3mf", name: "x")
        }
    }

    @Test func threeMFTransformIsRowVector() throws {
        let m = simd_double4x4(try #require(ThreeMFTransform(values: [1, 0, 0, 0, 1, 0, 0, 0, 1, 7, 8, 9])))
        let p = m * SIMD4<Double>(1, 2, 3, 1)
        #expect(p == SIMD4(8, 10, 12, 1))
    }
}
