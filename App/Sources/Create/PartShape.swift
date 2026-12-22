// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Sampo3DGeometry

/// The parts Make a Part offers (forge-ios#227), each one of Sampo3D's generators (forge D-61),
/// sized from the capture's dimensions: what people pick, what each asks for, and the words in a
/// description that choose it. The geometry is the core's.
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

    /// The generator in Sampo3D's core that makes it.
    var generatorID: String {
        switch self {
        case .spacer: "spacer"
        case .holder: "round-holder"
        case .box: "box-with-lid"
        case .block: "block"
        }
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

    /// The generator setting each prompt fills, by prompt id. The generator's other settings
    /// (a holder's or box's wall and clearance) keep its defaults.
    var settings: [String: String] {
        switch self {
        case .spacer: [DimensionPrompt.outerDiameter.id: "outer_diameter", DimensionPrompt.holeDiameter.id: "hole_diameter",
                       DimensionPrompt.height.id: "height"]
        case .holder: [DimensionPrompt.holdsWidth.id: "holds_diameter", DimensionPrompt.height.id: "height"]
        case .box: [DimensionPrompt.insideSize.id: "inner_width", DimensionPrompt.insideDepth.id: "inner_depth",
                    DimensionPrompt.insideHeight.id: "inner_height"]
        case .block: [DimensionPrompt.width.id: "width", DimensionPrompt.depth.id: "depth", DimensionPrompt.height.id: "height"]
        }
    }

    /// The generator's values for millimeters by prompt id.
    func generatorValues(_ millimeters: [String: Double]) -> GeneratorValues {
        var values: GeneratorValues = [:]
        for (prompt, value) in millimeters {
            if let setting = settings[prompt] { values[setting] = .number(value) }
        }
        return values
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
