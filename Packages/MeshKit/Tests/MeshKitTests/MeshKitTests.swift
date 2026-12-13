// SPDX-License-Identifier: MPL-2.0
import Foundation
import Testing
@testable import MeshKit

private func near(_ a: Double, _ b: Double, _ tolerance: Double) -> Bool { abs(a - b) <= tolerance }
private func near(_ a: Vec3, _ b: Vec3, _ tolerance: Double = 1e-9) -> Bool { length(a - b) <= tolerance }

@Suite("Units and axes")
struct ConversionTests {
    @Test("Object Capture's meters, Y up, become millimeters, Z up")
    func yUpMeters() {
        let units = SourceUnits.objectCapture
        #expect(near(units.toPrintSpace(Vec3(0, 1, 0)), Vec3(0, 0, 1000)))   // up stays up
        #expect(near(units.toPrintSpace(Vec3(0, 0, 1)), Vec3(0, -1000, 0)))  // front faces the viewer (−Y)
        #expect(near(units.toPrintSpace(Vec3(1, 0, 0)), Vec3(1000, 0, 0)))
    }

    @Test("Faces stay outward through the turn")
    func handednessKept() {
        let cube = Fixtures.box(.zero, Vec3(0.02, 0.03, 0.04))  // meters
        let converted = cube.converted(from: .objectCapture)
        #expect(near(converted.signedVolume, 20 * 30 * 40, 1e-6))
        let size = converted.bounds.size
        #expect(near(size.x, 20, 1e-9) && near(size.y, 40, 1e-9) && near(size.z, 30, 1e-9))
    }

    @Test("Z-up centimeters scale without turning")
    func zUpCentimeters() {
        let units = SourceUnits(metersPerUnit: 0.01, upAxis: .z)
        #expect(near(units.toPrintSpace(Vec3(1, 2, 3)), Vec3(10, 20, 30)))
    }

    @Test("Centering stands the mesh on the bed")
    func centerOnBed() {
        let b = Fixtures.box(Vec3(5, 5, 5), Vec3(15, 25, 35)).centeredOnBed().bounds
        #expect(near(b.min, Vec3(-5, -10, 0)) && near(b.max, Vec3(5, 10, 30)))
    }
}

@Suite("Repair")
struct RepairTests {
    @Test("Seams weld into one watertight piece")
    func weldsSeams() {
        let split = Fixtures.splitBox()
        #expect(!split.health.isWatertight)
        let (mesh, report) = split.repaired()
        #expect(mesh.positions.count == 8)
        #expect(report.weldedVertices == 28)
        #expect(report.health.isWatertight)
        #expect(near(mesh.signedVolume, 1000, 1e-9))
    }

    @Test("Holes close and the volume comes back")
    func fillsHoles() {
        let sphere = Fixtures.sphere(radius: 10)
        let holed = Fixtures.punching(sphere) { $0.z < -8 }  // the bottom cap, like an unflipped scan
        #expect(holed.health.boundaryEdges > 0)
        let (mesh, report) = holed.repaired()
        #expect(report.filledHoles == 1)
        #expect(report.health.isWatertight)
        // The patch is flat where the sphere was round: slightly less volume, never more.
        #expect(mesh.signedVolume > 0.97 * sphere.signedVolume)
        #expect(mesh.signedVolume <= sphere.signedVolume + 1e-6)
    }

    @Test("Several holes, including one that isn't flat")
    func fillsSeveralHoles() {
        let sphere = Fixtures.sphere(radius: 10)
        let holed = Fixtures.punching(sphere) { $0.x > 8.5 || $0.y > 8.5 || ($0.z > 3 && $0.z < 5 && $0.x < 0) }
        let (mesh, report) = holed.repaired()
        #expect(report.filledHoles >= 2)
        #expect(report.health.isWatertight)
        #expect(mesh.signedVolume > 0.85 * sphere.signedVolume)
    }

    @Test("Inside-out and mixed-up faces turn outward")
    func orients() {
        var box = Fixtures.box()
        box.faces = box.faces.enumerated().map { $0.offset % 3 == 0 ? $0.element.flipped : $0.element }
        #expect(box.health.misorientedEdges > 0)
        let (mesh, report) = box.repaired()
        #expect(report.health.isWatertight)
        #expect(mesh.signedVolume > 0)

        let inverted = Mesh(positions: Fixtures.box().positions, faces: Fixtures.box().faces.map(\.flipped))
        #expect(inverted.signedVolume < 0)
        #expect(inverted.repaired().mesh.signedVolume > 0)
    }

    @Test("Floating specks are dropped, the object kept")
    func dropsFloaters() {
        let main = Fixtures.sphere(radius: 10)
        let speck = Fixtures.box(Vec3(30, 30, 30), Vec3(30.5, 30.5, 30.5))
        let both = Mesh(positions: main.positions + speck.positions,
                        faces: main.faces + speck.faces.map { Face($0.a + main.positions.count, $0.b + main.positions.count, $0.c + main.positions.count) })
        let (mesh, report) = both.repaired()
        #expect(report.removedComponents == 1)
        #expect(mesh.health.components == 1)
        #expect(mesh.bounds.max.x < 11)
    }

    @Test("Degenerate and repeated faces go")
    func dropsDegenerates() {
        var box = Fixtures.box()
        box.faces += [Face(0, 0, 1), box.faces[0], Face(0, 1, 1)]
        let (_, report) = box.repaired()
        #expect(report.removedFaces == 3)
        #expect(report.health.isWatertight)
    }
}

@Suite("Plane cut")
struct PlaneCutTests {
    @Test("A cut box keeps the part above and a flat, closed base")
    func cutsBox() {
        let (mesh, report) = Fixtures.box().cut(by: .horizontal(z: 2.5))
        #expect(report.cappedLoops == 1)
        #expect(near(report.capArea, 100, 1e-9))
        #expect(mesh.health.isWatertight)
        #expect(near(mesh.signedVolume, 750, 1e-9))
        #expect(near(mesh.bounds.min.z, 2.5, 1e-12))
        // The cap faces down.
        let base = mesh.faces.filter { f in mesh.indicesOn(f).allSatisfy { near(mesh.positions[$0].z, 2.5, 1e-9) } }
        #expect(!base.isEmpty && base.allSatisfy { mesh.normal(of: $0).z < -0.999 })
    }

    @Test("A cut through a tube leaves a ring-shaped cap with its hole")
    func cutsTube() {
        let tube = Fixtures.tube()
        #expect(tube.health.isWatertight)
        let (mesh, report) = tube.cut(by: .horizontal(z: 5))
        #expect(report.cappedLoops == 2)
        #expect(mesh.health.isWatertight)
        #expect(near(mesh.signedVolume, tube.signedVolume * 0.75, 1e-6))
        #expect(near(report.capArea, tube.signedVolume / 20, 1e-6))
    }

    @Test("A tilted cut through a sphere closes")
    func cutsSphereTilted() {
        let sphere = Fixtures.sphere(radius: 10)
        let (mesh, report) = sphere.cut(by: Plane(point: Vec3(0, 0, -3), normal: Vec3(0.2, 0.1, 1)))
        #expect(report.cappedLoops == 1)
        #expect(mesh.health.isWatertight)
        #expect(mesh.signedVolume > 0 && mesh.signedVolume < sphere.signedVolume)
    }

    @Test("Cutting exactly along existing faces replaces them with the cap")
    func cutsOnFaces() {
        let (mesh, _) = Fixtures.box().cut(by: .horizontal(z: 0))
        #expect(mesh.health.isWatertight)
        #expect(near(mesh.signedVolume, 1000, 1e-9))
    }

    @Test("The suggested base is the lowest flat region")
    func suggestsBase() {
        // A box standing on a thin, wider slab of "tabletop" the scan picked up.
        let slab = Fixtures.box(Vec3(-10, -10, 0), Vec3(20, 20, 0.3))
        let object = Fixtures.box(Vec3(0, 0, 0.3), Vec3(10, 10, 30))
        let merged = Mesh(positions: slab.positions + object.positions,
                          faces: slab.faces + object.faces.map { Face($0.a + 8, $0.b + 8, $0.c + 8) })
        let plane = BaseSuggestion.plane(for: merged)
        #expect(plane.normal == Vec3(0, 0, 1))
        #expect(plane.point.z > 0.3 && plane.point.z < 1.5)

        // A sphere's nearly flat underside: a small flat spot, not a slice through the middle.
        let sphere = BaseSuggestion.plane(for: Fixtures.sphere(radius: 10))
        #expect(sphere.point.z > -10 && sphere.point.z < -9)

        // No flat region low down (a cone standing on its tip): a sliver off the bottom.
        let tip = Fixtures.sphere(radius: 10).mapped { Vec3($0.x * (1 + $0.z / 10) / 2, $0.y * (1 + $0.z / 10) / 2, $0.z) }
        let tipPlane = BaseSuggestion.plane(for: tip)
        #expect(near(tipPlane.point.z, -10 + 0.2, 1e-9))
    }
}

@Suite("Scale")
struct ScaleTests {
    @Test("Matches a measured width, the same factor on every axis")
    func matchesDimension() throws {
        let box = Fixtures.box(.zero, Vec3(40, 20, 10))
        let factor = try #require(box.scaleFactor(toMatch: 42.1, along: .x))
        let scaled = box.scaled(by: factor)
        #expect(near(scaled.bounds.size.x, 42.1, 1e-9))
        #expect(near(scaled.bounds.size.y, 20 * factor, 1e-9))
        #expect(near(scaled.bounds.min.z, 0, 1e-12))  // still on its base
        #expect(near(scaled.signedVolume, box.signedVolume * factor * factor * factor, 1e-6))
    }

    @Test("No factor for a flat axis or a bad target")
    func refusesNonsense() {
        let flat = Mesh(positions: [Vec3(0, 0, 0), Vec3(1, 0, 0), Vec3(0, 1, 0)], faces: [Face(0, 1, 2)])
        #expect(flat.scaleFactor(toMatch: 5, along: .z) == nil)
        #expect(Fixtures.box().scaleFactor(toMatch: 0, along: .x) == nil)
        #expect(Fixtures.box().scaleFactor(toMatch: -.infinity, along: .x) == nil)
    }
}

@Suite("Decimation")
struct DecimationTests {
    @Test("Down to the budget, still watertight, the shape kept")
    func decimatesSphere() {
        let sphere = Fixtures.sphere(radius: 20, rings: 60, segments: 120)
        #expect(sphere.triangleCount > 14_000)
        let small = sphere.decimated(to: 2_000)
        #expect(small.triangleCount <= 2_000)
        #expect(small.triangleCount > 1_500)
        #expect(small.health.isWatertight)
        #expect(abs(small.signedVolume - sphere.signedVolume) / sphere.signedVolume < 0.03)
        let size = small.bounds.size
        #expect(near(size.x, 40, 1) && near(size.z, 40, 1))
    }

    @Test("A flat-sided box loses its extra triangles without changing shape")
    func flatSides() {
        let box = Fixtures.box().cut(by: .horizontal(z: 3)).mesh
        let small = box.decimated(to: 12)
        #expect(small.health.isWatertight)
        #expect(near(small.signedVolume, 700, 1e-6))
    }

    @Test("Below the budget nothing changes")
    func underBudget() {
        let box = Fixtures.box()
        #expect(box.decimated(to: 1_000) == box)
    }
}

@Suite("Files")
struct ExportTests {
    @Test("Binary STL round-trips")
    func stlRoundTrip() throws {
        let box = Fixtures.box(.zero, Vec3(10, 20, 30))
        let data = STLWriter.data(for: box, header: "solid scan")
        #expect(data.count == 84 + 12 * 50)
        #expect(!data.starts(with: Array("solid".utf8)))
        let back = try STLReader.mesh(from: data).repaired().mesh
        #expect(back.health.isWatertight)
        #expect(near(back.signedVolume, 6000, 1e-3))
    }

    @Test("3MF is a zip with the model in millimeters and its provenance")
    func threeMF() throws {
        let provenance = Provenance(title: "Knob <scan>", application: "Forge 1.0", created: Date(timeIntervalSince1970: 1_797_000_000), source: "Object Capture & on-device reconstruction")
        let data = ThreeMFWriter.data(for: Fixtures.box(), provenance: provenance)
        #expect(data.starts(with: [0x50, 0x4B, 0x03, 0x04]))
        let text = String(decoding: data, as: UTF8.self)
        #expect(text.contains("[Content_Types].xml") && text.contains("_rels/.rels") && text.contains("3D/3dmodel.model"))
        #expect(text.contains("unit=\"millimeter\""))
        #expect(text.contains("Knob &lt;scan&gt;") && text.contains("Object Capture &amp; on-device"))
        #expect(text.contains("<metadata name=\"CreationDate\">2026-12-11</metadata>"))
        #expect(text.components(separatedBy: "<triangle ").count - 1 == 12)
    }

    @Test("A 3MF with several objects places each with its own build item and carries a thumbnail")
    func threeMFObjects() throws {
        let provenance = Provenance(title: "Plate", application: "Forge 1.0", source: "A kept plate")
        let png = Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
        let objects = [
            ThreeMFObject(name: "Box & lid", mesh: Fixtures.box()),
            ThreeMFObject(name: "Moved", mesh: Fixtures.box(), transform: [1, 0, 0, 0, 1, 0, 0, 0, 1, 12.5, -3, 0.125]),
        ]
        let data = ThreeMFWriter.data(for: objects, provenance: provenance, thumbnail: png)
        let text = String(decoding: data, as: UTF8.self)
        #expect(text.contains("<object id=\"1\" type=\"model\" name=\"Box &amp; lid\">"))
        #expect(text.contains("<item objectid=\"1\" transform=\"1.0 0 0 0 1.0 0 0 0 1.0 0 0 0\"/>"))
        #expect(text.contains("<item objectid=\"2\" transform=\"1.0 0 0 0 1.0 0 0 0 1.0 12.5 -3.0 0.125\"/>"))
        #expect(text.contains("Metadata/thumbnail.png") && text.contains("relationships/metadata/thumbnail"))
        #expect(text.contains("ContentType=\"image/png\""))
        #expect(text.components(separatedBy: "<triangle ").count - 1 == 24)
    }

    @Test("CRC-32 matches the standard check value")
    func crc() {
        #expect(CRC32.checksum(Data("123456789".utf8)) == 0xCBF4_3926)
    }
}

@Suite("Recipes")
struct RecipeTests {
    @Test("A scan becomes a printable mesh, and its recipe replays to the same mesh")
    func pipelineAndReplay() throws {
        // A sphere in meters, Y up, with seams split and its bottom open, like a scan.
        var source = Fixtures.sphere(radius: 0.02, rings: 30, segments: 60)
        source = source.mapped { Vec3($0.x, $0.z, -$0.y) }  // Z-up fixture → Y-up source
        source = Fixtures.punching(source) { $0.y < -0.018 }
        var split = Mesh()
        for f in source.faces {
            let base = split.positions.count
            split.positions += [source.positions[f.a], source.positions[f.b], source.positions[f.c]]
            split.faces.append(Face(base, base + 1, base + 2))
        }

        let scan = PrintableScan(source: split, units: .objectCapture, triangleBudget: 2_000)
        #expect(scan.repairReport.health.isWatertight)
        #expect(scan.prepared.triangleCount <= 2_000)
        let cut = scan.suggestedCut
        let unscaled = scan.finished(.init(cut: cut, cutIsSuggested: true))
        let factor = try #require(unscaled.scaleFactor(toMatch: 41, along: .x))
        let choices = PrintableScan.Choices(cut: cut, cutIsSuggested: true, scale: factor,
                                            scaleReference: ScaleReference(axis: .x, targetMM: 41, source: "typed"))
        let finished = scan.finished(choices)
        #expect(finished.health.isWatertight)
        #expect(near(finished.bounds.size.x, 41, 1e-6))
        #expect(near(finished.bounds.min.z, 0, 1e-9))

        let recipe = MeshRecipe(
            source: .init(file: "captures/2026-12-10T1532/model.usdz", capture: "objectCapture", detail: "reduced", reconstructedOn: "device"),
            operations: scan.operations(choices),
            outputs: ["v1/scan.stl", "v1/scan.3mf"],
            provenance: Provenance(title: "Scan", application: "Forge", source: "test")
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(MeshRecipe.self, from: encoder.encode(recipe))
        #expect(decoded.operations.map(\.name) == ["convertUnits", "repair", "decimate", "planeCut", "repair", "scale", "centerOnBed"])
        let replayed = decoded.apply(to: split)
        #expect(replayed.triangleCount == finished.triangleCount)
        #expect(near(replayed.signedVolume, finished.signedVolume, 1e-6))
    }

    @Test("Unknown operations are refused, not skipped")
    func unknownOperation() {
        let json = Data(#"{"op":"smooth","iterations":3}"#.utf8)
        #expect(throws: DecodingError.self) { try JSONDecoder().decode(MeshOperation.self, from: json) }
    }
}

extension Mesh {
    func indicesOn(_ f: Face) -> [Int] { f.indices }
}

@Test("The spec's recipe example decodes and replays")
func recipeExampleDecodes() throws {
    let example = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("spec/examples/mesh-recipe.json")
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    let recipe = try decoder.decode(MeshRecipe.self, from: Data(contentsOf: example))
    #expect(recipe.operations.map(\.name) == ["convertUnits", "repair", "planeCut", "repair", "scale", "centerOnBed"])
    // A 30 mm ball in meters, Y up, standing on its pole.
    let ball = Fixtures.sphere(radius: 0.015).mapped { Vec3($0.x, $0.z, -$0.y) }
    let mesh = recipe.apply(to: ball)
    #expect(mesh.health.isWatertight)
    #expect(near(mesh.bounds.min.z, 0, 1e-9))
}
