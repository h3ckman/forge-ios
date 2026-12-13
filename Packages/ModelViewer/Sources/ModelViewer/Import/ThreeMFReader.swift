// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import simd
#if canImport(FoundationXML)
import FoundationXML
#endif

/// Reads the geometry of a 3MF package (3MF Core spec 1.3): every build item becomes one
/// object with its transform baked in. Components are followed, including the Production
/// extension's `p:path` (OrcaSlicer, Bambu Studio and PrusaSlicer projects keep objects in
/// separate model parts). Units come from the model's `unit` attribute. Colors, materials,
/// slicer settings and plates are ignored for now: this is geometry only.
enum ThreeMFReader {
    static func read(_ data: Data, fallbackName: String) throws -> [ImportedObject] {
        // The mesh keeps its placement; MeshImport centers it and records where it was.
        try placed(data, fallbackName: fallbackName).map {
            ImportedObject(name: $0.name, mesh: $0.mesh.transformed(by: $0.transform), placement: .zero)
        }
    }

    /// Every build item: its mesh in its own coordinates (millimeters) and its transform.
    static func placed(_ data: Data, fallbackName: String) throws -> [PlacedObject] {
        let zip = try ZipReader(data)
        let rootPath = try rootModelPath(zip)
        var cache: [String: ModelPart] = [:]

        func part(_ path: String) throws -> ModelPart {
            let key = path.lowercased()
            if let p = cache[key] { return p }
            guard let entry = zip.entry(path) else { throw MeshImportError.malformed("\(path) is missing from the package") }
            let p = try ModelPart.parse(try zip.contents(of: entry))
            cache[key] = p
            return p
        }

        let root = try part(rootPath)
        let unit = root.unitScale
        var objects: [PlacedObject] = []

        // Builds an object's mesh in its own coordinates, following components (depth-limited).
        func mesh(objectID: String, in partPath: String, depth: Int) throws -> TriangleMesh? {
            guard depth < 16 else { throw MeshImportError.malformed("components nest too deeply") }
            let p = try part(partPath)
            guard let object = p.objects[objectID] else { return nil }
            var pieces: [TriangleMesh] = []
            if let m = object.mesh { pieces.append(m) }
            for c in object.components {
                guard let m = try mesh(objectID: c.objectID, in: c.path ?? partPath, depth: depth + 1) else { continue }
                pieces.append(m.transformed(by: c.transform))
            }
            return pieces.isEmpty ? nil : TriangleMesh.merged(pieces)
        }

        for (n, item) in root.items.enumerated() {
            guard let m = try mesh(objectID: item.objectID, in: item.path ?? rootPath, depth: 0) else { continue }
            // In millimeters: the mesh scaled by the unit, and the transform conjugated by it so
            // that transform · mesh is the unit-scaled placed mesh.
            let scale = simd_double4x4(diagonal: SIMD4(unit, unit, unit, 1))
            let mesh = unit == 1 ? m : m.transformed(by: scale)
            let transform = unit == 1 ? item.transform : scale * item.transform * scale.inverse
            let name = root.objects[item.objectID]?.name ?? (root.items.count > 1 ? "\(fallbackName) \(n + 1)" : fallbackName)
            objects.append(PlacedObject(name: name, mesh: mesh, transform: transform))
        }
        return objects
    }

    /// The model part named by the package relationships (`_rels/.rels`), else the usual path.
    static func rootModelPath(_ zip: ZipReader) throws -> String {
        if let rels = zip.entry("_rels/.rels"), let data = try? zip.contents(of: rels) {
            let finder = RelationshipFinder()
            let parser = XMLParser(data: data)
            parser.delegate = finder
            parser.parse()
            if let target = finder.modelTarget, zip.entry(target) != nil { return target }
        }
        if zip.entry("3D/3dmodel.model") != nil { return "3D/3dmodel.model" }
        if let any = zip.entries.keys.sorted().first(where: { $0.lowercased().hasSuffix(".model") }) { return any }
        throw MeshImportError.malformed("the package has no 3D model")
    }
}

private final class RelationshipFinder: NSObject, XMLParserDelegate {
    var modelTarget: String?
    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?, qualifiedName: String?,
                attributes: [String: String] = [:]) {
        guard name == "Relationship", modelTarget == nil,
              let type = attributes["Type"], type.hasSuffix("/3dmodel"),
              let target = attributes["Target"] else { return }
        modelTarget = target
    }
}

/// One `.model` XML part: its objects and build items.
struct ModelPart {
    struct Component { var objectID: String; var path: String?; var transform: simd_double4x4 }
    struct Object { var name: String?; var mesh: TriangleMesh?; var components: [Component] = [] }
    struct Item { var objectID: String; var path: String?; var transform: simd_double4x4 }

    var unitScale: Double = 1
    var objects: [String: Object] = [:]
    var items: [Item] = []

    static func parse(_ data: Data) throws -> ModelPart {
        let handler = ModelPartParser()
        let parser = XMLParser(data: data)
        parser.delegate = handler
        guard parser.parse() else {
            throw MeshImportError.malformed(handler.error ?? parser.parserError?.localizedDescription ?? "the model can't be read")
        }
        if let error = handler.error { throw MeshImportError.malformed(error) }
        return handler.part
    }

    /// Millimeters per unit (3MF Core: micron, millimeter, centimeter, inch, foot, meter).
    static func scale(forUnit unit: String) -> Double? {
        switch unit {
        case "micron": 0.001
        case "millimeter": 1
        case "centimeter": 10
        case "inch": 25.4
        case "foot": 304.8
        case "meter": 1000
        default: nil
        }
    }

    /// A 3MF transform: twelve numbers, row-major 4×3, points as row vectors
    /// (`[x y z 1] · M`), so the translation is the last three numbers.
    static func transform(_ string: String?) -> simd_double4x4? {
        guard let string else { return matrix_identity_double4x4 }
        let v = string.split(whereSeparator: \.isWhitespace).compactMap { Double($0) }
        guard v.count == 12 else { return nil }
        return simd_double4x4(columns: (
            SIMD4(v[0], v[1], v[2], 0),
            SIMD4(v[3], v[4], v[5], 0),
            SIMD4(v[6], v[7], v[8], 0),
            SIMD4(v[9], v[10], v[11], 1)))
    }
}

private final class ModelPartParser: NSObject, XMLParserDelegate {
    var part = ModelPart()
    var error: String?

    private var objectID: String?
    private var object = ModelPart.Object()
    private var positions: [SIMD3<Float>] = []
    private var indices: [UInt32] = []
    private var inMesh = false

    /// Attributes are matched by local name so any namespace prefix works (`p:path`, `path`).
    private func attribute(_ attributes: [String: String], _ local: String) -> String? {
        if let v = attributes[local] { return v }
        return attributes.first { $0.key.hasSuffix(":" + local) }?.value
    }

    func parser(_ parser: XMLParser, didStartElement element: String, namespaceURI: String?, qualifiedName: String?,
                attributes: [String: String] = [:]) {
        let name = element.split(separator: ":").last.map(String.init) ?? element
        switch name {
        case "model":
            if let unit = attributes["unit"] {
                guard let s = ModelPart.scale(forUnit: unit) else { fail("unknown unit \(unit)"); return }
                part.unitScale = s
            }
        case "object":
            objectID = attributes["id"]
            object = ModelPart.Object(name: attributes["name"])
        case "mesh":
            inMesh = true
            positions = []
            indices = []
        case "vertex" where inMesh:
            guard let x = attributes["x"].flatMap(Float.init), let y = attributes["y"].flatMap(Float.init),
                  let z = attributes["z"].flatMap(Float.init) else { fail("a vertex can't be read"); return }
            positions.append(SIMD3(x, y, z))
        case "triangle" where inMesh:
            guard let a = attributes["v1"].flatMap(UInt32.init), let b = attributes["v2"].flatMap(UInt32.init),
                  let c = attributes["v3"].flatMap(UInt32.init) else { fail("a triangle can't be read"); return }
            indices.append(a); indices.append(b); indices.append(c)
        case "component":
            guard let id = attributes["objectid"], let m = ModelPart.transform(attributes["transform"]) else {
                fail("a component can't be read"); return
            }
            object.components.append(.init(objectID: id, path: attribute(attributes, "path"), transform: m))
        case "item":
            guard let id = attributes["objectid"], let m = ModelPart.transform(attributes["transform"]) else {
                fail("a build item can't be read"); return
            }
            part.items.append(.init(objectID: id, path: attribute(attributes, "path"), transform: m))
        default: break
        }
    }

    func parser(_ parser: XMLParser, didEndElement element: String, namespaceURI: String?, qualifiedName: String?) {
        let name = element.split(separator: ":").last.map(String.init) ?? element
        switch name {
        case "mesh":
            inMesh = false
            guard indices.allSatisfy({ Int($0) < positions.count }) else { fail("a triangle points to a missing vertex"); return }
            object.mesh = TriangleMesh(positions: positions, indices: indices)
        case "object":
            if let id = objectID { part.objects[id] = object }
            objectID = nil
        default: break
        }
    }

    private func fail(_ message: String) {
        if error == nil { error = message }
    }
}
