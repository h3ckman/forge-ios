// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import Foundation
import ProjectFormat
import ProjectStore

/// The parts Create can make on the device today (forge-ios#227): each one closed shell from
/// `ShapeMesh.loft`, sized from the capture's dimensions. These stand in for the generator
/// core on Manifold (forge D-61); parts with holes through them and curves (hooks, brackets,
/// clips, knobs) wait for it.
enum PartShape: String, CaseIterable, Identifiable, Codable, Sendable {
    case spacer, holder, box, block

    var id: String { rawValue }

    var title: String {
        switch self {
        case .spacer: String(localized: "Spacer")
        case .holder: String(localized: "Round holder")
        case .box: String(localized: "Box with a lid")
        case .block: String(localized: "Block")
        }
    }

    var symbol: String {
        switch self {
        case .spacer: "circle.circle"
        case .holder: "cylinder"
        case .box: "shippingbox"
        case .block: "cube"
        }
    }

    /// What it is, in a line.
    var summary: String {
        switch self {
        case .spacer: String(localized: "A ring with a hole through it: a washer, standoff or bushing.")
        case .holder: String(localized: "A round cup that holds something by its size.")
        case .box: String(localized: "An open box and a lid with a lip, side by side on the plate.")
        case .block: String(localized: "A solid block the size you measured, to check a fit or replace a simple part.")
        }
    }

    /// The template it fills (forge `templates/create-templates.json`), for AI's suggestion.
    var templateID: String? {
        switch self {
        case .spacer: "round-spacer"
        case .holder: "round-holder"
        case .box: "box-with-lid"
        case .block: nil
        }
    }

    init?(templateID: String) {
        guard let shape = Self.allCases.first(where: { $0.templateID == templateID }) else { return nil }
        self = shape
    }

    /// The dimensions it's made from, in the order they're asked for.
    var prompts: [DimensionPrompt] {
        switch self {
        case .spacer: [.outerDiameter, .holeDiameter, .height]
        case .holder: [.holdsWidth, .height]
        case .box: [.insideSize, .insideDepth, .insideHeight]
        case .block: [.width, .depth, .height]
        }
    }

    /// The shape a description asks for, by its words; `nil` when it names none of them.
    static func matching(_ description: String) -> PartShape? {
        let words = Set(description.lowercased().split { !$0.isLetter }.map(String.init))
        let triggers: [(Set<String>, PartShape)] = [
            (["spacer", "spacers", "washer", "washers", "standoff", "standoffs", "bushing", "shim", "ring"], .spacer),
            (["box", "case", "container", "bin", "tray", "lid", "organizer", "organiser"], .box),
            (["holder", "cup", "pot", "sleeve", "stand"], .holder),
            (["block", "replacement", "cube", "brick", "plug", "foot"], .block),
        ]
        return triggers.first { !$0.0.isDisjoint(with: words) }?.1
    }
}

/// What *Make It* can do with the capture as it stands: make a shape, or what's missing first.
struct PartPlan: Equatable {
    var shape: PartShape?
    /// Millimeters by prompt id, from the capture's best readings.
    var values: [String: Double] = [:]
    /// The dimensions still needed.
    var missing: [DimensionPrompt] = []
    /// Why these values can't make the part (a hole wider than the ring).
    var problem: String?

    var isReady: Bool { shape != nil && missing.isEmpty && problem == nil }

    /// The reason Make It can't go yet, in a sentence; `nil` when it can.
    var blocker: String? {
        guard let shape else {
            return String(localized: "Choose what to make: a spacer, a round holder, a box with a lid or a block.")
        }
        if !missing.isEmpty {
            let names = missing.map { $0.label.lowercased() }.formatted(.list(type: .and))
            return String(localized: "Add the \(names) to make the \(shape.title.lowercased()).")
        }
        return problem
    }
}

enum PartMaker {
    /// Walls, floors and lids, in millimeters, where the person gave none.
    static let wall = 2.0
    /// Room between a box and its lid's lip, so the lid fits without force.
    static let lidClearance = 0.3

    @MainActor static func plan(for session: CaptureSession) -> PartPlan {
        let shape = session.partShape ?? PartShape.matching(session.description)
        guard let shape else { return PartPlan() }
        var plan = PartPlan(shape: shape)
        for prompt in shape.prompts {
            if let value = value(prompt, in: session) {
                plan.values[prompt.id] = value
            } else {
                plan.missing.append(prompt)
            }
        }
        if plan.missing.isEmpty { plan.problem = problem(shape, plan.values) }
        return plan
    }

    /// The best reading for `prompt`, or for the overall size it can stand in for: *Use* on the
    /// camera gives width, depth and height, which size any of the shapes.
    @MainActor static func value(_ prompt: DimensionPrompt, in session: CaptureSession) -> Double? {
        func reading(_ p: DimensionPrompt) -> Double? {
            session.record.dimensions.first {
                $0.prompt == p.id || $0.label.caseInsensitiveCompare(p.label) == .orderedSame
            }?.best?.valueMM
        }
        if let own = reading(prompt) { return own }
        switch prompt {
        case .outerDiameter: return reading(.width)
        case .holdsWidth: return reading(.width).map { $0 - 2 * wall }
        case .insideSize: return reading(.width).map { $0 - 2 * wall }
        case .insideDepth: return reading(.depth).map { $0 - 2 * wall }
        case .insideHeight: return reading(.height).map { $0 - wall }
        default: return nil
        }
    }

    static func problem(_ shape: PartShape, _ v: [String: Double]) -> String? {
        if v.values.contains(where: { $0 <= 0 || !$0.isFinite }) { return String(localized: "Every size needs to be more than 0 mm.") }
        if v.values.contains(where: { $0 > 1000 }) { return String(localized: "That's over a metre: check the sizes are in millimeters.") }
        if shape == .spacer, let outer = v[DimensionPrompt.outerDiameter.id], let hole = v[DimensionPrompt.holeDiameter.id], hole >= outer - 1 {
            return String(localized: "The hole needs to be at least 1 mm smaller than the outside diameter.")
        }
        return nil
    }

    /// The part as triangles: millimeters, Z up, standing on Z = 0, centred in X and Y.
    static func mesh(_ shape: PartShape, values v: [String: Double], sides: Int = 96) -> ShapeMesh {
        typealias M = ShapeMesh
        switch shape {
        case .spacer:
            let ro = (v[DimensionPrompt.outerDiameter.id] ?? 12) / 2, ri = (v[DimensionPrompt.holeDiameter.id] ?? 5) / 2
            let h = v[DimensionPrompt.height.id] ?? 10
            return M.tube(sides: sides, outerRadius: ro, innerRadius: ri, height: h)
        case .holder:
            let ri = (v[DimensionPrompt.holdsWidth.id] ?? 40) / 2 + lidClearance, ro = ri + wall
            let h = max(v[DimensionPrompt.height.id] ?? 40, wall + 1)
            return M.loft(start: [0, 0, 0], rings: [
                M.circle(radius: ro, z: 0, sides: sides), M.circle(radius: ro, z: h, sides: sides),
                M.circle(radius: ri, z: h, sides: sides), M.circle(radius: ri, z: wall, sides: sides),
            ], end: [0, 0, wall])
        case .box:
            let w = v[DimensionPrompt.insideSize.id] ?? 60, d = v[DimensionPrompt.insideDepth.id] ?? 40
            let h = v[DimensionPrompt.insideHeight.id] ?? 25
            let (ow, od, oh) = (w + 2 * wall, d + 2 * wall, h + wall)
            let box = M.loft(start: [0, 0, 0], rings: [
                M.rectangle(width: ow, depth: od, z: 0), M.rectangle(width: ow, depth: od, z: oh),
                M.rectangle(width: w, depth: d, z: oh), M.rectangle(width: w, depth: d, z: wall),
            ], end: [0, 0, wall])
            // The lid prints upside down: a plate, and a lip that sits inside the box's walls.
            let (lw, ld) = (w - 2 * lidClearance, d - 2 * lidClearance)
            let lip = 1.2, lipHeight = min(5, h / 2)
            let lid = M.loft(start: [0, 0, 0], rings: [
                M.rectangle(width: ow, depth: od, z: 0), M.rectangle(width: ow, depth: od, z: wall),
                M.rectangle(width: lw, depth: ld, z: wall), M.rectangle(width: lw, depth: ld, z: wall + lipHeight),
                M.rectangle(width: lw - 2 * lip, depth: ld - 2 * lip, z: wall + lipHeight),
                M.rectangle(width: lw - 2 * lip, depth: ld - 2 * lip, z: wall),
            ], end: [0, 0, wall])
            let gap = 10.0
            return M.merged([box.translated([-(ow + gap) / 2, 0, 0]), lid.translated([(ow + gap) / 2, 0, 0])])
        case .block:
            let w = v[DimensionPrompt.width.id] ?? 20, d = v[DimensionPrompt.depth.id] ?? 20, h = v[DimensionPrompt.height.id] ?? 20
            return M.loft(start: [0, 0, 0], rings: [M.rectangle(width: w, depth: d, z: 0), M.rectangle(width: w, depth: d, z: h)],
                          end: [0, 0, h])
        }
    }

    /// What a made part records beside its model, so it can be made again (forge D-61: every
    /// made model records its settings).
    struct Record: Codable {
        var shape: PartShape
        var template: String?
        var valuesMM: [String: Double]
        var application: String
        var created: Date
    }

    /// Builds the part, puts it in the capture's next iteration folder (`vN/<name>.stl` and its
    /// record), and saves the project. Returns where the model is.
    @MainActor static func make(_ plan: PartPlan, from session: CaptureSession, to location: ProjectLocation) async throws -> ScanModelSession.Saved {
        guard let shape = plan.shape, plan.isReady else { throw MakeError.notReady(plan.blocker ?? "") }
        let name = ProjectLayout.projectFolderName(from: session.description) ?? shape.title
        let fm = FileManager.default
        let iteration = ProjectLayout.nextIterationFolder { fm.fileExists(atPath: session.staging.appendingPathComponent($0).path) }
        let folder = session.staging.appendingPathComponent(iteration, isDirectory: true)
        let values = plan.values
        let record = Record(shape: shape, template: shape.templateID, valuesMM: values,
                            application: ScanModelSession.applicationName, created: .now)
        try await Task.detached(priority: .userInitiated) {
            try fm.createDirectory(at: folder, withIntermediateDirectories: true)
            try mesh(shape, values: values).stl(header: "Thingforge part: \(shape.rawValue)")
                .write(to: folder.appendingPathComponent("\(name).stl"))
            try JSONEncoder.forge.encode(record).write(to: folder.appendingPathComponent("\(name).part.json"))
        }.value
        let project = try await session.save(to: location)
        return ScanModelSession.Saved(project: project, model: project.appendingPathComponent("\(iteration)/\(name).stl"), location: location)
    }

    enum MakeError: LocalizedError {
        case notReady(String)
        var errorDescription: String? {
            switch self { case .notReady(let reason): reason }
        }
    }
}
