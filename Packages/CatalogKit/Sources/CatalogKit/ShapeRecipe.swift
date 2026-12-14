// SPDX-License-Identifier: MPL-2.0
import Foundation

/// A simple shape Thingforge builds on the device (Originals, forge `catalog/originals.json`):
/// a kind and its sizes. Watertight, millimeters, Z up, standing on Z = 0 and centered in X
/// and Y, so the plate can take it as it comes.
public struct ShapeRecipe: Hashable, Codable, Sendable {
    public enum Kind: String, Codable, Sendable, CaseIterable {
        /// width, depth, height
        case box
        /// diameter, height
        case cylinder
        /// outer_diameter, inner_diameter, height
        case tube
        /// across_flats, height
        case hexPrism
        /// bottom_diameter, top_diameter (0 for a point), height
        case cone
        /// base, height
        case pyramid
    }

    public struct Parameter: Hashable, Codable, Sendable, Identifiable {
        public var name: String
        public var title: String
        public var defaultValue: Double
        public var min: Double
        public var max: Double
        public var step: Double
        public var unit: String
        public var description: String?
        public var id: String { name }

        public init(name: String, title: String, defaultValue: Double, min: Double, max: Double, step: Double = 0.5, unit: String = "mm", description: String? = nil) {
            self.name = name
            self.title = title
            self.defaultValue = defaultValue
            self.min = min
            self.max = max
            self.step = step
            self.unit = unit
            self.description = description
        }

        enum CodingKeys: String, CodingKey { case name, title, defaultValue = "default", min, max, step, unit, description }

        public init(from decoder: any Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            name = try c.decode(String.self, forKey: .name)
            title = try c.decode(String.self, forKey: .title)
            defaultValue = try c.decode(Double.self, forKey: .defaultValue)
            min = try c.decode(Double.self, forKey: .min)
            max = try c.decode(Double.self, forKey: .max)
            step = try c.decodeIfPresent(Double.self, forKey: .step) ?? 0.5
            unit = try c.decodeIfPresent(String.self, forKey: .unit) ?? "mm"
            description = try c.decodeIfPresent(String.self, forKey: .description)
        }
    }

    /// `less` must stay at least `by` below `than`.
    public struct Rule: Hashable, Codable, Sendable {
        public var less: String
        public var than: String
        public var by: Double
        public var message: String
        public init(less: String, than: String, by: Double, message: String) {
            self.less = less
            self.than = than
            self.by = by
            self.message = message
        }
    }

    public var kind: Kind
    public var parameters: [Parameter]
    public var rules: [Rule]

    public init(kind: Kind, parameters: [Parameter], rules: [Rule] = []) {
        self.kind = kind
        self.parameters = parameters
        self.rules = rules
    }

    private enum CodingKeys: String, CodingKey { case kind, parameters, rules }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        kind = try c.decode(Kind.self, forKey: .kind)
        parameters = try c.decode([Parameter].self, forKey: .parameters)
        rules = try c.decodeIfPresent([Rule].self, forKey: .rules) ?? []
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(kind, forKey: .kind)
        try c.encode(parameters, forKey: .parameters)
        if !rules.isEmpty { try c.encode(rules, forKey: .rules) }
    }

    public typealias Values = [String: Double]

    public var defaults: Values { Dictionary(uniqueKeysWithValues: parameters.map { ($0.name, $0.defaultValue) }) }

    /// Values clamped to each parameter's range; missing ones take the default.
    public func resolved(_ values: Values) -> Values {
        var out = defaults
        for p in parameters {
            if let v = values[p.name], v.isFinite { out[p.name] = Swift.min(Swift.max(v, p.min), p.max) }
        }
        return out
    }

    /// Why these values can't make the shape, in the recipe's words; empty when they can.
    public func problems(_ values: Values) -> [String] {
        let v = resolved(values)
        return rules.compactMap { rule in
            guard let less = v[rule.less], let than = v[rule.than] else { return nil }
            return less <= than - rule.by ? nil : rule.message
        }
    }

    public func dimensions(_ values: Values) -> Dimensions {
        let v = resolved(values)
        let h = v["height"] ?? 0
        switch kind {
        case .box: return Dimensions(x: v["width"] ?? 0, y: v["depth"] ?? 0, z: h)
        case .cylinder: return Dimensions(x: v["diameter"] ?? 0, y: v["diameter"] ?? 0, z: h)
        case .tube: return Dimensions(x: v["outer_diameter"] ?? 0, y: v["outer_diameter"] ?? 0, z: h)
        case .hexPrism:
            let flats = v["across_flats"] ?? 0
            return Dimensions(x: flats * 2 / 3.0.squareRoot(), y: flats, z: h)
        case .cone:
            let d = Swift.max(v["bottom_diameter"] ?? 0, v["top_diameter"] ?? 0)
            return Dimensions(x: d, y: d, z: h)
        case .pyramid: return Dimensions(x: v["base"] ?? 0, y: v["base"] ?? 0, z: h)
        }
    }

    /// The shape as triangles. `segments` is how many sides a round shape gets.
    public func mesh(_ values: Values, segments: Int = 96) -> ShapeMesh {
        let v = resolved(values)
        let h = v["height"] ?? 1
        let round = Swift.max(segments, 8)
        switch kind {
        case .box:
            let w = v["width"] ?? 1, d = v["depth"] ?? 1
            // A unit square prism, turned so its sides face the axes, stretched to size.
            return .prism(sides: 4, bottomRadius: 0.5 * 2.0.squareRoot(), topRadius: nil, height: h, rotation: .pi / 4)
                .scaled(x: w, y: d)
        case .cylinder:
            return .prism(sides: round, bottomRadius: (v["diameter"] ?? 1) / 2, topRadius: nil, height: h)
        case .tube:
            return .tube(sides: round, outerRadius: (v["outer_diameter"] ?? 2) / 2, innerRadius: (v["inner_diameter"] ?? 1) / 2, height: h)
        case .hexPrism:
            return .prism(sides: 6, bottomRadius: (v["across_flats"] ?? 1) / 3.0.squareRoot(), topRadius: nil, height: h)
        case .cone:
            return .prism(sides: round, bottomRadius: (v["bottom_diameter"] ?? 1) / 2, topRadius: (v["top_diameter"] ?? 0) / 2, height: h)
        case .pyramid:
            let b = v["base"] ?? 1
            return .prism(sides: 4, bottomRadius: b / 2.0.squareRoot(), topRadius: 0, height: h, rotation: .pi / 4)
        }
    }
}

/// Triangles for a built shape: positions in millimeters and counter-clockwise faces seen
/// from outside.
public struct ShapeMesh: Hashable, Sendable {
    public var positions: [SIMD3<Double>]
    public var faces: [SIMD3<Int>]

    public init(positions: [SIMD3<Double>], faces: [SIMD3<Int>]) {
        self.positions = positions
        self.faces = faces
    }

    /// Enclosed volume in cubic millimeters (the divergence theorem over the faces).
    public var volume: Double {
        faces.reduce(0) { sum, f in
            let a = positions[f.x], b = positions[f.y], c = positions[f.z]
            let cross = SIMD3(b.y * c.z - b.z * c.y, b.z * c.x - b.x * c.z, b.x * c.y - b.y * c.x)
            return sum + (a.x * cross.x + a.y * cross.y + a.z * cross.z) / 6
        }
    }

    /// Every edge is shared by exactly two faces running opposite ways: closed and consistently wound.
    public var isWatertight: Bool {
        var edges: [SIMD2<Int>: Int] = [:]
        for f in faces {
            for (a, b) in [(f.x, f.y), (f.y, f.z), (f.z, f.x)] { edges[SIMD2(a, b), default: 0] += 1 }
        }
        return edges.allSatisfy { edge, count in count == 1 && edges[SIMD2(edge.y, edge.x)] == 1 }
    }

    /// Binary STL, for saving a built shape into a project.
    public func stl(header: String = "Thingforge Originals") -> Data {
        var data = Data(header.utf8.prefix(80))
        data.append(Data(count: 80 - data.count))
        func append<T>(_ value: T) { withUnsafeBytes(of: value) { data.append(contentsOf: $0) } }
        append(UInt32(faces.count).littleEndian)
        for f in faces {
            let a = positions[f.x], b = positions[f.y], c = positions[f.z]
            let u = b - a, v = c - a
            var n = SIMD3(u.y * v.z - u.z * v.y, u.z * v.x - u.x * v.z, u.x * v.y - u.y * v.x)
            let length = (n.x * n.x + n.y * n.y + n.z * n.z).squareRoot()
            if length > 0 { n /= length }
            for p in [n, a, b, c] {
                append(Float(p.x).bitPattern.littleEndian)
                append(Float(p.y).bitPattern.littleEndian)
                append(Float(p.z).bitPattern.littleEndian)
            }
            append(UInt16(0))
        }
        return data
    }

    public func scaled(x sx: Double, y sy: Double) -> ShapeMesh {
        ShapeMesh(positions: positions.map { SIMD3($0.x * sx, $0.y * sy, $0.z) }, faces: faces)
    }

    /// A regular prism, frustum or (with `topRadius` 0) pyramid with `sides` sides.
    /// `topRadius` nil means the same as the bottom.
    public static func prism(sides n: Int, bottomRadius rb: Double, topRadius: Double?, height h: Double, rotation: Double = 0) -> ShapeMesh {
        let rt = topRadius ?? rb
        func ring(_ r: Double, _ z: Double) -> [SIMD3<Double>] {
            (0..<n).map { i in
                let a = rotation + 2 * .pi * Double(i) / Double(n)
                return SIMD3(r * cos(a), r * sin(a), z)
            }
        }
        var positions = ring(rb, 0)
        var faces: [SIMD3<Int>] = []
        let bottomCenter = positions.count
        positions.append(SIMD3(0, 0, 0))
        for i in 0..<n { faces.append(SIMD3(bottomCenter, (i + 1) % n, i)) }
        if rt <= 0 {
            let apex = positions.count
            positions.append(SIMD3(0, 0, h))
            for i in 0..<n { faces.append(SIMD3(i, (i + 1) % n, apex)) }
        } else {
            let top = positions.count
            positions += ring(rt, h)
            let topCenter = positions.count
            positions.append(SIMD3(0, 0, h))
            for i in 0..<n {
                let j = (i + 1) % n
                faces.append(SIMD3(i, j, top + j))
                faces.append(SIMD3(i, top + j, top + i))
                faces.append(SIMD3(topCenter, top + i, top + j))
            }
        }
        return ShapeMesh(positions: positions, faces: faces)
    }

    public static func tube(sides n: Int, outerRadius ro: Double, innerRadius ri: Double, height h: Double) -> ShapeMesh {
        func ring(_ r: Double, _ z: Double) -> [SIMD3<Double>] {
            (0..<n).map { i in
                let a = 2 * .pi * Double(i) / Double(n)
                return SIMD3(r * cos(a), r * sin(a), z)
            }
        }
        // Rings: outer bottom, outer top, inner bottom, inner top.
        let ob = 0, ot = n, ib = 2 * n, it = 3 * n
        let positions = ring(ro, 0) + ring(ro, h) + ring(ri, 0) + ring(ri, h)
        var faces: [SIMD3<Int>] = []
        for i in 0..<n {
            let j = (i + 1) % n
            faces.append(SIMD3(ob + i, ob + j, ot + j)); faces.append(SIMD3(ob + i, ot + j, ot + i))   // outside wall
            faces.append(SIMD3(ib + i, it + j, ib + j)); faces.append(SIMD3(ib + i, it + i, it + j))   // hole wall, facing in
            faces.append(SIMD3(ot + i, ot + j, it + j)); faces.append(SIMD3(ot + i, it + j, it + i))   // top ring
            faces.append(SIMD3(ob + i, ib + j, ob + j)); faces.append(SIMD3(ob + i, ib + i, ib + j))   // bottom ring
        }
        return ShapeMesh(positions: positions, faces: faces)
    }
}

public extension ShapeMesh {
    /// The mesh moved by `offset` millimeters.
    func translated(_ offset: SIMD3<Double>) -> ShapeMesh {
        ShapeMesh(positions: positions.map { $0 + offset }, faces: faces)
    }

    /// Several meshes as one, for bodies that don't touch (a box and its lid side by side).
    static func merged(_ meshes: [ShapeMesh]) -> ShapeMesh {
        var result = ShapeMesh(positions: [], faces: [])
        for mesh in meshes {
            let base = result.positions.count
            result.positions += mesh.positions
            result.faces += mesh.faces.map { $0 &+ SIMD3(repeating: base) }
        }
        return result
    }

    /// One closed shell through `rings`, each with the same number of points, joined in order
    /// and capped by fans to `start` and `end`: a profile turned or swept round an axis, such
    /// as a cup (outside up, inside down) or a lid with a lip. Each ring runs counterclockwise
    /// seen from above, and the first ring is the bottom, so the faces point outwards.
    static func loft(start: SIMD3<Double>, rings: [[SIMD3<Double>]], end: SIMD3<Double>) -> ShapeMesh {
        guard let n = rings.first?.count, n >= 3, rings.allSatisfy({ $0.count == n }) else {
            return ShapeMesh(positions: [], faces: [])
        }
        var positions = [start]
        var faces: [SIMD3<Int>] = []
        for ring in rings { positions += ring }
        let endIndex = positions.count
        positions.append(end)
        func index(_ ring: Int, _ i: Int) -> Int { 1 + ring * n + i % n }
        for i in 0..<n { faces.append(SIMD3(0, index(0, i + 1), index(0, i))) }
        for k in 0..<(rings.count - 1) {
            for i in 0..<n {
                let (a, b, c, d) = (index(k, i), index(k, i + 1), index(k + 1, i + 1), index(k + 1, i))
                faces.append(SIMD3(a, b, c))
                faces.append(SIMD3(a, c, d))
            }
        }
        let last = rings.count - 1
        for i in 0..<n { faces.append(SIMD3(endIndex, index(last, i), index(last, i + 1))) }
        return ShapeMesh(positions: positions, faces: faces)
    }

    /// A circle of `sides` points at height `z`, counterclockwise seen from above.
    static func circle(radius r: Double, z: Double, sides n: Int) -> [SIMD3<Double>] {
        (0..<n).map { i in
            let a = 2 * .pi * Double(i) / Double(n)
            return SIMD3(r * cos(a), r * sin(a), z)
        }
    }

    /// A rectangle `width` along X by `depth` along Y, centred, at height `z`, counterclockwise
    /// seen from above.
    static func rectangle(width w: Double, depth d: Double, z: Double) -> [SIMD3<Double>] {
        [SIMD3(-w / 2, -d / 2, z), SIMD3(w / 2, -d / 2, z), SIMD3(w / 2, d / 2, z), SIMD3(-w / 2, d / 2, z)]
    }
}
