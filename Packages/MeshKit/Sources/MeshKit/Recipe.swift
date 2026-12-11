// SPDX-License-Identifier: MPL-2.0
import Foundation

/// Why a model was scaled: the dimension it was matched to (forge D-45 fused dimensions).
public struct ScaleReference: Codable, Sendable, Hashable {
    /// The bounding-box extent that was matched.
    public var axis: MeshAxis
    /// The value it was matched to, mm.
    public var targetMM: Double
    /// The capture's dimension, when the value came from one (`PartDimension.id`).
    public var dimension: UUID?
    /// That reading's source (`typed`, `lidar`, …), as `capture.json` names it.
    public var source: String?

    public init(axis: MeshAxis, targetMM: Double, dimension: UUID? = nil, source: String? = nil) {
        self.axis = axis
        self.targetMM = targetMM
        self.dimension = dimension
        self.source = source
    }
}

/// One step from a scan to a printable mesh. Each is plain data, so the steps can be saved,
/// shown, changed and run again on the same source (`MeshRecipe`).
public enum MeshOperation: Sendable, Hashable {
    /// From the source's units and up axis to millimeters, Z up.
    case convertUnits(SourceUnits)
    /// Weld, clean, orient and close (`Mesh.repaired`).
    case repair(RepairOptions)
    /// Collapse edges down to about this many triangles.
    case decimate(targetTriangles: Int)
    /// Cut away what's below the plane and cap it flat. `suggested` records that Forge picked
    /// the plane (`BaseSuggestion`) and the person kept it.
    case planeCut(Plane, suggested: Bool)
    /// Grow or shrink evenly; `reference` says what it was matched to.
    case scale(factor: Double, reference: ScaleReference?)
    /// Stand it on Z = 0, centered on the origin.
    case centerOnBed

    public var name: String {
        switch self {
        case .convertUnits: "convertUnits"
        case .repair: "repair"
        case .decimate: "decimate"
        case .planeCut: "planeCut"
        case .scale: "scale"
        case .centerOnBed: "centerOnBed"
        }
    }

    /// Runs the step.
    public func apply(to mesh: Mesh) -> Mesh {
        switch self {
        case .convertUnits(let units): mesh.converted(from: units)
        case .repair(let options): mesh.repaired(options).mesh
        case .decimate(let target): mesh.decimated(to: target)
        case .planeCut(let plane, _): mesh.cut(by: plane).mesh
        case .scale(let factor, _): mesh.scaled(by: factor)
        case .centerOnBed: mesh.centeredOnBed()
        }
    }
}

extension MeshOperation: Codable {
    private enum Keys: String, CodingKey {
        case op, units, options, targetTriangles, plane, suggested, factor, reference
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        switch try c.decode(String.self, forKey: .op) {
        case "convertUnits": self = .convertUnits(try c.decode(SourceUnits.self, forKey: .units))
        case "repair": self = .repair(try c.decode(RepairOptions.self, forKey: .options))
        case "decimate": self = .decimate(targetTriangles: try c.decode(Int.self, forKey: .targetTriangles))
        case "planeCut": self = .planeCut(try c.decode(Plane.self, forKey: .plane), suggested: try c.decodeIfPresent(Bool.self, forKey: .suggested) ?? false)
        case "scale": self = .scale(factor: try c.decode(Double.self, forKey: .factor), reference: try c.decodeIfPresent(ScaleReference.self, forKey: .reference))
        case "centerOnBed": self = .centerOnBed
        case let other:
            throw DecodingError.dataCorruptedError(forKey: .op, in: c, debugDescription: "Unknown mesh operation “\(other)”.")
        }
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: Keys.self)
        try c.encode(name, forKey: .op)
        switch self {
        case .convertUnits(let units): try c.encode(units, forKey: .units)
        case .repair(let options): try c.encode(options, forKey: .options)
        case .decimate(let target): try c.encode(target, forKey: .targetTriangles)
        case .planeCut(let plane, let suggested):
            try c.encode(plane, forKey: .plane)
            try c.encode(suggested, forKey: .suggested)
        case .scale(let factor, let reference):
            try c.encode(factor, forKey: .factor)
            try c.encodeIfPresent(reference, forKey: .reference)
        case .centerOnBed: break
        }
    }
}

/// How a printable model was made from a scan: the source file and every step, in order.
/// Saved beside the model as `<name>.recipe.json` (schema: forge-ios
/// `spec/mesh-recipe.schema.json`), so the model can be rebuilt from the scan with one step
/// changed, and so anyone can see what was done to it.
public struct MeshRecipe: Codable, Sendable, Hashable {
    public static let currentFormat = 1
    public static let fileExtension = "recipe.json"

    public struct Source: Codable, Sendable, Hashable {
        /// Path of the source model relative to the project, e.g. `captures/2026-12-10T1532/model.usdz`.
        public var file: String
        /// How it was made: `objectCapture` (guided), `photos` (taken or imported), `mixed` (both).
        public var capture: String
        /// The reconstruction detail (`reduced`, `medium`, `full`, `raw`).
        public var detail: String
        /// Where it was reconstructed: `device` or `mac`.
        public var reconstructedOn: String

        public init(file: String, capture: String, detail: String, reconstructedOn: String) {
            self.file = file
            self.capture = capture
            self.detail = detail
            self.reconstructedOn = reconstructedOn
        }
    }

    public var format: Int
    public var source: Source
    public var operations: [MeshOperation]
    /// The files written, relative to the project.
    public var outputs: [String]
    public var provenance: Provenance

    public init(source: Source, operations: [MeshOperation], outputs: [String] = [], provenance: Provenance) {
        self.format = Self.currentFormat
        self.source = source
        self.operations = operations
        self.outputs = outputs
        self.provenance = provenance
    }

    /// Runs every step on the source mesh (as read from `source.file`, in its own units).
    public func apply(to source: Mesh) -> Mesh {
        operations.reduce(source) { $1.apply(to: $0) }
    }
}
