// SPDX-License-Identifier: MPL-2.0
import Foundation

// A part as a declarative geometry program (forge `spec/csg-program.schema.json`, D-51):
// written by large models from scratch and by Create's manual edit tools alike. It is data:
// the app checks it here, resolves its parameters and expressions into a `CSGNode` tree,
// and hands that to a `GeometryKernel` (Manifold on device) to build and check the mesh.

/// The program's operations.
public enum CSGOp: String, Sendable, Hashable, CaseIterable {
    case box, cylinder, sphere, extrude, revolve, text, mesh
    case translate, rotate, scale, resize, mirror, planeCut
    case union, difference, intersection

    public var isSolid: Bool { [.box, .cylinder, .sphere, .extrude, .revolve, .text, .mesh].contains(self) }
    public var isStep: Bool { [.translate, .rotate, .scale, .resize, .mirror, .planeCut].contains(self) }
}

/// A node with every parameter and expression resolved to millimeters (or degrees): what a
/// geometry kernel builds.
public struct CSGNode: Sendable, Hashable {
    public var id: String
    public var op: CSGOp
    public var size: [Double]?
    public var center = false
    public var radius: Double?
    public var radiusTop: Double?
    public var height: Double?
    public var points: [[Double]]?
    public var angle: Double?
    public var text: String?
    public var fontSize: Double?
    public var vector: [Double]?
    public var offset: Double?
    public var path: String?
    public var sha256: String?
    public var children: [CSGNode] = []
}

/// An axis-aligned box, x y z in millimeters.
public struct Bounds3: Sendable, Hashable, Codable {
    public var min: [Double]
    public var max: [Double]

    public init(min: [Double], max: [Double]) {
        self.min = min
        self.max = max
    }

    public var size: [Double] { zip(min, max).map { $1 - $0 } }

    var corners: [[Double]] {
        [0, 1].flatMap { i in [0, 1].flatMap { j in [0, 1].map { k in [i == 0 ? min[0] : max[0], j == 0 ? min[1] : max[1], k == 0 ? min[2] : max[2]] } } }
    }

    static func around(_ points: [[Double]]) -> Bounds3 {
        Bounds3(min: (0..<3).map { a in points.map { $0[a] }.min() ?? 0 }, max: (0..<3).map { a in points.map { $0[a] }.max() ?? 0 })
    }

    func union(_ other: Bounds3) -> Bounds3 { Bounds3(min: zip(min, other.min).map(Swift.min), max: zip(max, other.max).map(Swift.max)) }
    func intersection(_ other: Bounds3) -> Bounds3 { Bounds3(min: zip(min, other.min).map(Swift.max), max: zip(max, other.max).map(Swift.min)) }
}

/// What a kernel made of a program.
public struct GeometryBuild: Sendable {
    public var bounds: Bounds3?
    /// Triangles, once a real kernel builds them: positions are x y z triples, indices three per triangle.
    public var positions: [Float]
    public var indices: [UInt32]
    /// `nil` when the kernel doesn't build a mesh, so can't say.
    public var watertight: Bool?
    /// Bounds are estimates (text, partial revolves, tilted plane cuts).
    public var approximate: Bool

    public init(bounds: Bounds3?, positions: [Float] = [], indices: [UInt32] = [], watertight: Bool? = nil, approximate: Bool = false) {
        self.bounds = bounds
        self.positions = positions
        self.indices = indices
        self.watertight = watertight
        self.approximate = approximate
    }
}

/// Builds the solid a program describes. The app's kernel is Manifold on device (DesignKit);
/// `BoundsKernel` stands in for checks and tests.
public protocol GeometryKernel: Sendable {
    var name: String { get }
    /// Builds `root`. A `mesh` node names its file by project path and SHA-256; the kernel
    /// loads it.
    func build(_ root: CSGNode) async throws -> GeometryBuild
}

/// Computes only the part's bounding box, exactly for axis-aligned parts and conservatively
/// otherwise. Enough to check sizes and the bed; it builds no mesh, so says nothing about
/// watertightness.
public struct BoundsKernel: GeometryKernel {
    /// Sizes of the project's meshes by path, from the input's `meshes`.
    public var meshSizes: [String: [Double]]

    public init(meshSizes: [String: [Double]] = [:]) { self.meshSizes = meshSizes }

    public var name: String { "Bounds only" }

    public func build(_ root: CSGNode) async throws -> GeometryBuild {
        var approximate = false
        let bounds = self.bounds(root, approximate: &approximate)
        return GeometryBuild(bounds: bounds, approximate: approximate)
    }

    func bounds(_ n: CSGNode, approximate: inout Bool) -> Bounds3? {
        func z(_ h: Double) -> (Double, Double) { n.center ? (-h / 2, h / 2) : (0, h) }
        let kids = n.children.map { bounds($0, approximate: &approximate) }
        switch n.op {
        case .box:
            let s = n.size ?? [0, 0, 0]
            return n.center ? Bounds3(min: s.map { -$0 / 2 }, max: s.map { $0 / 2 }) : Bounds3(min: [0, 0, 0], max: s)
        case .cylinder:
            let r = Swift.max(n.radius ?? 0, n.radiusTop ?? n.radius ?? 0), (z0, z1) = z(n.height ?? 0)
            return Bounds3(min: [-r, -r, z0], max: [r, r, z1])
        case .sphere:
            let r = n.radius ?? 0
            return Bounds3(min: [-r, -r, -r], max: [r, r, r])
        case .extrude:
            let p = n.points ?? [], (z0, z1) = z(n.height ?? 0)
            return Bounds3(min: [p.map { $0[0] }.min() ?? 0, p.map { $0[1] }.min() ?? 0, z0], max: [p.map { $0[0] }.max() ?? 0, p.map { $0[1] }.max() ?? 0, z1])
        case .revolve:
            let p = n.points ?? [], r = p.map { $0[0] }.max() ?? 0
            if let a = n.angle, a < 360 { approximate = true }
            return Bounds3(min: [-r, -r, p.map { $0[1] }.min() ?? 0], max: [r, r, p.map { $0[1] }.max() ?? 0])
        case .text:
            approximate = true
            let size = n.fontSize ?? 0
            return Bounds3(min: [0, 0, 0], max: [0.62 * size * Double((n.text ?? "").count), size, n.height ?? 0])
        case .mesh:
            guard let path = n.path, let s = meshSizes[path] else { return nil }
            return Bounds3(min: [0, 0, 0], max: s)
        case .union:
            return kids.reduce(nil as Bounds3?) { acc, b in b.map { acc?.union($0) ?? $0 } ?? acc }
        case .difference:
            return kids.first ?? nil
        case .intersection:
            let all = kids.compactMap { $0 }
            guard all.count == kids.count, let first = all.first else { return nil }
            return all.dropFirst().reduce(first) { $0.intersection($1) }
        default:
            guard let child = kids.reduce(nil as Bounds3?, { acc, b in b.map { acc?.union($0) ?? $0 } ?? acc }) else { return nil }
            let v = n.vector ?? [0, 0, 0]
            switch n.op {
            case .translate:
                return Bounds3(min: zip(child.min, v).map(+), max: zip(child.max, v).map(+))
            case .scale:
                return .around(child.corners.map { zip($0, v).map(*) })
            case .rotate:
                if !v.allSatisfy({ $0.truncatingRemainder(dividingBy: 90) == 0 }) { approximate = true }
                return .around(child.corners.map { Self.rotate($0, by: v) })
            case .mirror:
                let len = sqrt(v.map { $0 * $0 }.reduce(0, +))
                guard len > 0 else { return child }
                let u = v.map { $0 / len }
                return .around(child.corners.map { p in let d = zip(p, u).map(*).reduce(0, +); return zip(p, u).map { $0 - 2 * d * $1 } })
            case .resize:
                let target = n.size ?? [0, 0, 0], s = child.size
                let given = (0..<3).filter { target[$0] > 0 && s[$0] > 0 }.map { target[$0] / s[$0] }
                let uniform = given.max() ?? 1
                let f = (0..<3).map { target[$0] > 0 && s[$0] > 0 ? target[$0] / s[$0] : uniform }
                return .around(child.corners.map { zip($0, f).map(*) })
            case .planeCut:
                let axis = v.firstIndex { $0 != 0 }
                guard let axis, v.filter({ $0 != 0 }).count == 1 else { approximate = true; return child }
                var b = child
                // The normal points at the removed side; `offset` is along the normal.
                if v[axis] > 0 { b.max[axis] = Swift.min(b.max[axis], n.offset ?? 0) }
                else { b.min[axis] = Swift.max(b.min[axis], -(n.offset ?? 0)) }
                return b
            default:
                return child
            }
        }
    }

    static func rotate(_ p: [Double], by degrees: [Double]) -> [Double] {
        var p = p
        for (axis, d) in degrees.enumerated() where d != 0 {
            let a = d * .pi / 180, c = cos(a), s = sin(a)
            let (i, j) = axis == 0 ? (1, 2) : axis == 1 ? (2, 0) : (0, 1)
            let (x, y) = (p[i], p[j])
            p[i] = (x * c - y * s).rounded(toPlaces: 9)
            p[j] = (x * s + y * c).rounded(toPlaces: 9)
        }
        return p
    }
}

extension Double {
    func rounded(toPlaces places: Int) -> Double {
        let f = pow(10, Double(places))
        return (self * f).rounded() / f
    }
}

// MARK: - Checking a program

/// What the app found when checking a program: problems block building it; warnings are
/// shown with it.
public struct CSGCheck: Sendable {
    public var problems: [String]
    public var warnings: [String]
    public var root: CSGNode?
    public var parameters: [String: Double]
    public var bounds: Bounds3?
    public var approximate: Bool

    /// The result as the `check_program` tool returns it to the model.
    public var json: JSONValue {
        var o = JSONObject([("passes", .bool(problems.isEmpty)), ("problems", .array(problems.map(JSONValue.string))),
                            ("warnings", .array(warnings.map(JSONValue.string)))])
        if let bounds {
            o["boundingBoxMM"] = .object(["min": .array(bounds.min.map { .number($0.rounded(toPlaces: 2)) }),
                                          "max": .array(bounds.max.map { .number($0.rounded(toPlaces: 2)) }),
                                          "size": .array(bounds.size.map { .number($0.rounded(toPlaces: 2)) })])
        }
        return .object(o)
    }
}

public enum CSGChecker {
    /// Checks a program's structure, parameters, expressions and fields, resolves it, and
    /// checks its bounding box against the bed.
    public static func check(_ program: JSONValue, bedMM: [Double] = [220, 220, 250], meshes: [String: (sha256: String, size: [Double])] = [:]) -> CSGCheck {
        var problems: [String] = [], warnings: [String] = []
        var result = CSGCheck(problems: [], warnings: [], root: nil, parameters: [:], bounds: nil, approximate: false)

        // Parameters.
        var parameters: [String: Double] = [:]
        for p in program["parameters"]?.arrayValue ?? [] {
            guard let name = p["name"]?.stringValue, let value = p["value"]?.numberValue else { problems.append("A parameter needs a name and a value"); continue }
            if name.range(of: "^[a-z][a-z0-9_]*$", options: .regularExpression) == nil { problems.append("Parameter \(name): use lower_snake_case") }
            if parameters[name] != nil { problems.append("Parameter \(name) is defined twice") }
            if let min = p["min"]?.numberValue, value < min { problems.append("Parameter \(name) = \(JSONValue.format(value)) is below its min \(JSONValue.format(min))") }
            if let max = p["max"]?.numberValue, value > max { problems.append("Parameter \(name) = \(JSONValue.format(value)) is above its max \(JSONValue.format(max))") }
            parameters[name] = value
        }
        result.parameters = parameters

        // Nodes and their graph.
        let nodes = program["nodes"]?.arrayValue ?? []
        var byID: [String: JSONValue] = [:]
        for node in nodes {
            guard let id = node["id"]?.stringValue else { problems.append("A node has no id"); continue }
            if byID[id] != nil { problems.append("Node id \(id) is used twice") } else { byID[id] = node }
        }
        guard let rootID = program["root"]?.stringValue, byID[rootID] != nil else {
            result.problems = problems + ["root must name a node"]
            return result
        }

        var visiting: Set<String> = [], used: Set<String> = []
        func resolve(_ id: String, path: String) -> CSGNode? {
            guard let raw = byID[id] else { problems.append("\(path): no node \(id)"); return nil }
            guard !visiting.contains(id) else { problems.append("\(id): its children lead back to it"); return nil }
            visiting.insert(id)
            defer { visiting.remove(id) }
            used.insert(id)
            guard let op = raw["op"]?.stringValue.flatMap(CSGOp.init(rawValue:)) else { problems.append("\(id): unknown op"); return nil }

            func number(_ key: String) -> Double? {
                guard let v = raw[key] else { return nil }
                return value(v, field: "\(id).\(key)")
            }
            func value(_ v: JSONValue, field: String) -> Double? {
                switch v {
                case .number(let n): return n
                case .string(let e):
                    do { return try CSGExpression.evaluate(e, parameters: parameters) } catch { problems.append("\(field): \(error)"); return nil }
                default: problems.append("\(field): expected a number or an expression"); return nil
                }
            }
            func vector(_ key: String, count: Int = 3) -> [Double]? {
                guard let items = raw[key]?.arrayValue else { return nil }
                guard items.count == count else { problems.append("\(id).\(key): needs \(count) values"); return nil }
                let values = items.enumerated().compactMap { value($1, field: "\(id).\(key)[\($0)]") }
                return values.count == count ? values : nil
            }
            func need(_ ok: Bool, _ message: String) { if !ok { problems.append("\(id) (\(op.rawValue)): \(message)") } }

            var node = CSGNode(id: id, op: op)
            node.center = raw["center"]?.boolValue ?? false
            node.size = vector("size")
            node.radius = number("radius")
            node.radiusTop = number("radiusTop")
            node.height = number("height")
            node.angle = number("angle")
            node.fontSize = number("fontSize")
            node.offset = number("offset")
            node.vector = vector("vector")
            node.text = raw["text"]?.stringValue
            node.path = raw["path"]?.stringValue
            node.sha256 = raw["sha256"]?.stringValue
            if let pts = raw["points"]?.arrayValue {
                node.points = pts.enumerated().compactMap { i, p in
                    guard let xy = p.arrayValue, xy.count == 2 else { problems.append("\(id).points[\(i)]: needs x and y"); return nil }
                    let v = xy.compactMap { value($0, field: "\(id).points[\(i)]") }
                    return v.count == 2 ? v : nil
                }
            }
            let childIDs = raw["children"]?.arrayValue?.compactMap(\.stringValue) ?? []
            node.children = childIDs.compactMap { resolve($0, path: id) }

            let positive = { (v: Double?) in (v ?? 0) > 0 }
            switch op {
            case .box: need(node.size.map { $0.allSatisfy { $0 > 0 } } ?? false, "size must be three positive lengths")
            case .cylinder: need(positive(node.radius) && positive(node.height) && (node.radiusTop ?? 1) >= 0, "needs a positive radius and height")
            case .sphere: need(positive(node.radius), "needs a positive radius")
            case .extrude: need((node.points?.count ?? 0) >= 3 && positive(node.height), "needs at least three points and a positive height")
            case .revolve:
                need((node.points?.count ?? 0) >= 3, "needs at least three points")
                need(node.points?.allSatisfy { $0[0] >= 0 } ?? true, "points must have x >= 0 (the distance from the axis)")
                need((node.angle ?? 360) > 0 && (node.angle ?? 360) <= 360, "angle must be between 0 and 360")
            case .text: need(!(node.text ?? "").isEmpty && positive(node.fontSize) && positive(node.height), "needs text, a fontSize and a height")
            case .mesh:
                need(!(node.path ?? "").isEmpty, "needs the mesh's path in the project")
                need(node.sha256?.range(of: "^[0-9a-f]{64}$", options: .regularExpression) != nil, "needs the mesh's SHA-256 (64 hex digits)")
                if let path = node.path, !meshes.isEmpty {
                    if let known = meshes[path] {
                        need(known.sha256 == node.sha256, "the SHA-256 doesn't match the project's \(path): the file changed")
                    } else {
                        problems.append("\(id) (mesh): no mesh \(path) in the project")
                    }
                }
            case .translate, .rotate, .scale, .mirror: need(node.vector != nil, "needs a vector")
            case .resize: need(node.size.map { $0.allSatisfy { $0 >= 0 } && $0.contains { $0 > 0 } } ?? false, "size needs a positive target on at least one axis (0 keeps proportion)")
            case .planeCut: need(node.vector.map { $0.contains { $0 != 0 } } ?? false, "needs the plane's normal as vector")
            case .union, .intersection, .difference: break
            }
            if op == .scale { need(node.vector?.allSatisfy { $0 != 0 } ?? true, "scale factors can't be 0") }
            if op == .mirror { need(node.vector?.contains { $0 != 0 } ?? true, "the mirror normal can't be zero") }
            if op.isSolid { need(childIDs.isEmpty, "a solid has no children") }
            if op.isStep { need(!childIDs.isEmpty, "needs at least one child to work on") }
            if op == .difference { need(childIDs.count >= 2, "needs a body and at least one thing to remove") }
            if op == .union || op == .intersection { need(!childIDs.isEmpty, "needs children") }
            return node
        }
        let root = resolve(rootID, path: "root")
        let unused = Set(byID.keys).subtracting(used)
        if !unused.isEmpty { warnings.append("Not part of the result: \(unused.sorted().joined(separator: ", "))") }

        if problems.isEmpty, let root {
            var approximate = false
            let kernel = BoundsKernel(meshSizes: meshes.mapValues(\.size))
            let bounds = kernel.bounds(root, approximate: &approximate)
            result.bounds = bounds
            result.approximate = approximate
            if let bounds {
                let size = bounds.size
                if size.contains(where: { $0 <= 0 }) { problems.append("The part is empty: its bounding box has no volume") }
                let fits = zip(size, bedMM).allSatisfy { $0 <= $1 } || (size[2] <= bedMM[2] && size[0] <= bedMM[1] && size[1] <= bedMM[0])
                if !fits {
                    problems.append("The part (\(size.map { JSONValue.format($0.rounded(toPlaces: 1)) }.joined(separator: " x ")) mm) doesn't fit the bed (\(bedMM.map { JSONValue.format($0) }.joined(separator: " x ")) mm): make it smaller or split it into parts")
                } else if zip(size, bedMM).contains(where: { $0 > $1 - 10 }) {
                    warnings.append("Less than 5 mm to spare on the bed")
                }
                if abs(bounds.min[2]) > 0.05 { warnings.append("The part's lowest point is at z = \(JSONValue.format(bounds.min[2].rounded(toPlaces: 2))) mm; it should sit on z = 0") }
            } else {
                warnings.append("Size unknown until the meshes are loaded")
            }
            if approximate { warnings.append("The bounding box is an estimate (text, partial revolves or tilted cuts)") }
        }
        result.root = problems.isEmpty ? root : nil
        result.problems = problems
        result.warnings = warnings
        return result
    }
}

// MARK: - Expressions

/// Arithmetic over parameter names: numbers, names, + - * / and parentheses. Evaluated by
/// this small parser, never by anything that runs code.
public enum CSGExpression {
    public struct Failure: Error, CustomStringConvertible, Sendable { public let description: String }

    public static func evaluate(_ text: String, parameters: [String: Double]) throws -> Double {
        var p = Parser(chars: Array(text), parameters: parameters)
        let v = try p.expression()
        p.skip()
        guard p.i == p.chars.count else { throw Failure(description: "unexpected \"\(String(p.chars[p.i...]))\" in \"\(text)\"") }
        guard v.isFinite else { throw Failure(description: "\"\(text)\" is not a finite number") }
        return v
    }

    private struct Parser {
        let chars: [Character]
        let parameters: [String: Double]
        var i = 0

        mutating func skip() { while i < chars.count, chars[i] == " " { i += 1 } }

        mutating func expression() throws -> Double {
            var v = try term()
            while true {
                skip()
                guard i < chars.count, chars[i] == "+" || chars[i] == "-" else { return v }
                let op = chars[i]; i += 1
                let r = try term()
                v = op == "+" ? v + r : v - r
            }
        }

        mutating func term() throws -> Double {
            var v = try factor()
            while true {
                skip()
                guard i < chars.count, chars[i] == "*" || chars[i] == "/" else { return v }
                let op = chars[i]; i += 1
                let r = try factor()
                if op == "/" && r == 0 { throw Failure(description: "division by zero") }
                v = op == "*" ? v * r : v / r
            }
        }

        mutating func factor() throws -> Double {
            skip()
            guard i < chars.count else { throw Failure(description: "expression ends too soon") }
            let c = chars[i]
            if c == "-" { i += 1; return -(try factor()) }
            if c == "(" {
                i += 1
                let v = try expression()
                skip()
                guard i < chars.count, chars[i] == ")" else { throw Failure(description: "missing )") }
                i += 1
                return v
            }
            if c.isNumber || c == "." {
                let start = i
                while i < chars.count, chars[i].isNumber || chars[i] == "." { i += 1 }
                guard let v = Double(String(chars[start..<i])) else { throw Failure(description: "bad number") }
                return v
            }
            if c.isLetter || c == "_" {
                let start = i
                while i < chars.count, chars[i].isLetter || chars[i].isNumber || chars[i] == "_" { i += 1 }
                let name = String(chars[start..<i])
                guard let v = parameters[name] else { throw Failure(description: "no parameter named \(name)") }
                return v
            }
            throw Failure(description: "unexpected \"\(c)\"")
        }
    }
}

// MARK: - The create.csg-program feature

/// Everything the app needs to run `create.csg-program`: the input, the `check_program`
/// tool, and the eval checks. Offered only on providers with room for it (larger models);
/// the on-device model uses `create.fill-template`.
public struct CSGProgramFeature: EvalFeature {
    public static let id = "create.csg-program"
    public static let defaultBed: [Double] = [220, 220, 250]

    public struct Mesh: Sendable, Hashable {
        public var path: String
        public var sha256: String
        public var sizeMM: [Double]
        public init(path: String, sha256: String, sizeMM: [Double]) {
            self.path = path
            self.sha256 = sha256
            self.sizeMM = sizeMM
        }
    }

    public let instructionSet: InstructionSet

    public init(instructionSet: InstructionSet) { self.instructionSet = instructionSet }

    public static func bundled() throws -> CSGProgramFeature { CSGProgramFeature(instructionSet: try ForgeAIContent.instructionSet(id)) }

    public func input(description: String, measurements: [FillTemplateFeature.Measurement], photoFacts: [String] = [],
                      meshes: [Mesh] = [], bedMM: [Double] = defaultBed) -> JSONValue {
        completing(.object([
            "description": .string(description),
            "measurements": FillTemplateFeature.measurementsJSON(measurements),
            "photoFacts": .array(photoFacts.map(JSONValue.string)),
            "meshes": .array(meshes.map { .object(["path": .string($0.path), "sha256": .string($0.sha256), "sizeMM": .array($0.sizeMM.map(JSONValue.number))]) }),
            "printer": .object(["bedMM": .array(bedMM.map(JSONValue.number))]),
        ]))
    }

    public func completing(_ input: JSONValue) -> JSONValue {
        guard case .object(var o) = input else { return input }
        if o["meshes"] == nil { o["meshes"] = .array([]) }
        if o["printer"] == nil { o["printer"] = .object(["bedMM": .array(Self.defaultBed.map(JSONValue.number))]) }
        return .object(o)
    }

    static func context(_ input: JSONValue) -> (bed: [Double], meshes: [String: (sha256: String, size: [Double])]) {
        let bed = input["printer"]?["bedMM"]?.arrayValue?.compactMap(\.numberValue) ?? defaultBed
        var meshes: [String: (sha256: String, size: [Double])] = [:]
        for m in input["meshes"]?.arrayValue ?? [] {
            if let path = m["path"]?.stringValue, let sha = m["sha256"]?.stringValue {
                meshes[path] = (sha, m["sizeMM"]?.arrayValue?.compactMap(\.numberValue) ?? [])
            }
        }
        return (bed.count == 3 ? bed : defaultBed, meshes)
    }

    /// Checks an answer's program in the context of the request's input.
    public func check(_ output: JSONValue, input: JSONValue) -> CSGCheck {
        let (bed, meshes) = Self.context(input)
        return CSGChecker.check(output["program"] ?? .null, bedMM: bed, meshes: meshes)
    }

    /// `check_program` checks against the bed and meshes of `input`, the request it serves.
    public func tools(for input: JSONValue) -> AIToolbox {
        let (bed, meshes) = Self.context(input)
        return AIToolbox(["check_program": { args in CSGChecker.check(args["program"] ?? .null, bedMM: bed, meshes: meshes).json }])
    }

    public func request(_ input: JSONValue, assistance: String = "help") -> AIRequest {
        AIRequest(instructionSet: instructionSet, input: input, assistance: assistance, tools: tools(for: input))
    }

    public func judge(_ output: JSONValue, input: JSONValue, checks: [JSONValue]) -> (failures: [String], adjustments: [String]) {
        let result = check(output, input: input)
        var failures = result.problems
        let program = output["program"] ?? .null
        let nodes = program["nodes"]?.arrayValue ?? []
        let ops = Set(nodes.compactMap { $0["op"]?.stringValue })
        let values = (program["parameters"]?.arrayValue ?? []).compactMap { $0["value"]?.numberValue }
        let questions = output["questions"]?.arrayValue ?? []
        for check in checks {
            let words = check["anyOf"]?.arrayValue?.compactMap(\.stringValue) ?? []
            switch check["check"]?.stringValue {
            case "valid": break
            case "uses":
                if !words.contains(where: ops.contains) { failures.append("uses none of \(words.joined(separator: ", "))") }
            case "sizeWithin":
                guard let size = result.bounds?.size else { failures.append("no size to check"); continue }
                let lo = check["min"]?.arrayValue?.compactMap(\.numberValue) ?? [], hi = check["max"]?.arrayValue?.compactMap(\.numberValue) ?? []
                let ok = (0..<3).allSatisfy { a in (lo.count < 3 || size[a] >= lo[a]) && (hi.count < 3 || size[a] <= hi[a]) }
                if !ok { failures.append("size \(size.map { JSONValue.format($0.rounded(toPlaces: 1)) }.joined(separator: " x ")) mm is outside the expected range") }
            case "parameters":
                let n = values.count
                if let least = check["atLeast"]?.numberValue, Double(n) < least { failures.append("\(n) parameters, expected at least \(Int(least))") }
                if let most = check["atMost"]?.numberValue, Double(n) > most { failures.append("\(n) parameters, expected at most \(Int(most))") }
            case "parameterValue":
                if let v = check["equals"]?.numberValue, !values.contains(where: { abs($0 - v) < 0.01 }) { failures.append("no parameter is \(JSONValue.format(v))") }
            case "usesMesh":
                let path = check["path"]?.stringValue
                if !nodes.contains(where: { $0["op"]?.stringValue == "mesh" && $0["path"]?.stringValue == path }) { failures.append("doesn't use the mesh \(path ?? "?")") }
            case "questions":
                if let least = check["atLeast"]?.numberValue, Double(questions.count) < least { failures.append("\(questions.count) questions, expected at least \(Int(least))") }
                if let most = check["atMost"]?.numberValue, Double(questions.count) > most { failures.append("\(questions.count) questions, expected at most \(Int(most))") }
            default:
                failures.append("unknown check \(check["check"]?.text() ?? "")")
            }
        }
        return (failures, result.warnings)
    }
}
