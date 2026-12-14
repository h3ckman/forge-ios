// SPDX-License-Identifier: AGPL-3.0-only
import CaptureKit
import Foundation
import ProjectFormat

/// A dimension worth asking for, numbers first (forge D-45): the ones that decide whether a
/// part fits. Picked from the description's words until the on-device model does it (D-09).
struct DimensionPrompt: Hashable, Identifiable, Sendable {
    /// Stable key, stored in `PartDimension.prompt`.
    let id: String
    /// The dimension's name once answered: "Hole diameter".
    let label: String
    /// The chip: "Hole diameter?"
    let question: String

    static let width = DimensionPrompt(id: "width", label: String(localized: "Overall width"), question: String(localized: "Width?"))
    static let depth = DimensionPrompt(id: "depth", label: String(localized: "Overall depth"), question: String(localized: "Depth?"))
    static let height = DimensionPrompt(id: "height", label: String(localized: "Overall height"), question: String(localized: "Height?"))
    static let holeDiameter = DimensionPrompt(id: "holeDiameter", label: String(localized: "Hole diameter"), question: String(localized: "Hole diameter?"))
    static let holdsWidth = DimensionPrompt(id: "holdsWidth", label: String(localized: "Size of what it holds"), question: String(localized: "Size of what it holds?"))
    static let screwSpacing = DimensionPrompt(id: "screwSpacing", label: String(localized: "Screw spacing"), question: String(localized: "Distance between screws?"))
    static let mountThickness = DimensionPrompt(id: "mountThickness", label: String(localized: "Thickness of what it mounts on"), question: String(localized: "Thickness it mounts on?"))
    static let insideSize = DimensionPrompt(id: "insideSize", label: String(localized: "Inside width"), question: String(localized: "Inside width?"))
    static let insideDepth = DimensionPrompt(id: "insideDepth", label: String(localized: "Inside depth"), question: String(localized: "Inside depth?"))
    static let insideHeight = DimensionPrompt(id: "insideHeight", label: String(localized: "Inside height"), question: String(localized: "Inside height?"))
    static let outerDiameter = DimensionPrompt(id: "outerDiameter", label: String(localized: "Outside diameter"), question: String(localized: "Outside diameter?"))

    static let all: [DimensionPrompt] = [.holeDiameter, .holdsWidth, .screwSpacing, .mountThickness, .insideSize, .insideDepth,
                                         .insideHeight, .outerDiameter, .width, .depth, .height]

    static func with(id: String) -> DimensionPrompt? { all.first { $0.id == id } }

    /// Words that make a prompt matter, matched against the description's words (lowercased).
    private static let triggers: [(words: Set<String>, prompt: DimensionPrompt)] = [
        (["hole", "holes", "screw", "screws", "bolt", "bolts", "peg", "pin", "shaft", "rod", "axle"], .holeDiameter),
        (["hook", "holder", "hold", "holds", "clip", "clamp", "rail", "hang", "hanger", "bracket", "mount", "stand"], .holdsWidth),
        (["wall", "screw", "screws", "bracket", "mount", "mounting", "plate"], .screwSpacing),
        (["clip", "clamp", "shelf", "desk", "table", "edge", "door"], .mountThickness),
        (["box", "lid", "case", "container", "cover", "cap", "tray", "organizer", "organiser", "bin"], .insideSize),
    ]

    /// Up to `limit` prompts that aren't answered yet: those the description points to, then
    /// the overall size.
    static func suggested(for description: String, answered: Set<String>, limit: Int = 4) -> [DimensionPrompt] {
        suggested(for: description, shape: PartShape.matching(description), answered: answered, limit: limit)
    }

    /// The prompts for `shape` when there is one, the part Make It will build; otherwise as above.
    static func suggested(for description: String, shape: PartShape?, answered: Set<String>, limit: Int = 4) -> [DimensionPrompt] {
        if let shape { return shape.prompts.filter { !answered.contains($0.id) } }
        let words = Set(description.lowercased().split { !$0.isLetter }.map(String.init))
        var prompts: [DimensionPrompt] = []
        for (trigger, prompt) in triggers where !trigger.isDisjoint(with: words) && !prompts.contains(prompt) {
            prompts.append(prompt)
        }
        prompts += [.width, .depth, .height]
        return Array(prompts.filter { !answered.contains($0.id) }.prefix(limit))
    }
}

/// Ways to start a description, shown as chips while it's empty: one for each part *Make It*
/// can build (`PartShape`), so a chip never leads somewhere that can't make anything.
enum DescriptionStarter: CaseIterable {
    case spacer, holder, box, replacement

    var text: String {
        switch self {
        case .box: String(localized: "A box with a lid for ")
        case .replacement: String(localized: "A replacement for ")
        case .holder: String(localized: "A holder for ")
        case .spacer: String(localized: "A spacer between ")
        }
    }

    /// The chip: a word or two, so it never needs truncating.
    var title: String {
        switch self {
        case .box: String(localized: "Box with a lid")
        case .replacement: String(localized: "Replacement part")
        case .holder: String(localized: "Holder")
        case .spacer: String(localized: "Spacer")
        }
    }
}

/// How a reading is shown: the value, and where it came from with how sure it is
/// ("measured", "LiDAR ±8 mm", "AI-inferred"; forge D-45).
enum ReadingText {
    static func value(_ mm: Double, locale: Locale = .current) -> String {
        String(localized: "\(mm.formatted(.number.precision(.fractionLength(1)).locale(locale))) mm")
    }

    /// "10 mm", "2.5 mm": a tolerance without a needless decimal.
    static func tolerance(_ mm: Double, locale: Locale = .current) -> String {
        mm.formatted(.number.precision(.fractionLength(0...1)).locale(locale)) + " mm"
    }

    static func source(_ reading: DimensionReading, locale: Locale = .current) -> String {
        let tolerance = reading.toleranceMM.map { "±" + Self.tolerance($0, locale: locale) }
        switch reading.source {
        case .typed: return tolerance.map { String(localized: "measured \($0)") } ?? String(localized: "measured")
        case .lidar: return tolerance.map { String(localized: "LiDAR \($0)") } ?? String(localized: "LiDAR")
        case .scan: return tolerance.map { String(localized: "scan \($0)") } ?? String(localized: "scan")
        case .aiInferred: return reading.aiProvider.map { String(localized: "AI-inferred, \($0)") } ?? String(localized: "AI-inferred")
        }
    }

    /// A sensor reading whose tolerance is too wide for its value to tell a fit from a miss
    /// (`Measuring.maximumRelativeTolerance`). Typed and inferred values are never flagged.
    static func isTooUncertain(_ reading: DimensionReading) -> Bool {
        (reading.source == .lidar || reading.source == .scan)
            && Measuring.isTooUncertain(valueMM: reading.valueMM, toleranceMM: reading.toleranceMM)
    }

    /// "42.0 mm, LiDAR ±8 mm"
    static func full(_ reading: DimensionReading, locale: Locale = .current) -> String {
        let ai = reading.ai && reading.source != .aiInferred ? String(localized: ", AI-corrected") : ""
        return "\(value(reading.valueMM, locale: locale)), \(source(reading, locale: locale))\(ai)"
    }

    static func symbol(for source: DimensionSource) -> String {
        switch source {
        case .typed: "pencil.and.ruler"
        case .lidar: "camera.metering.matrix"
        case .scan: "cube.transparent"
        case .aiInferred: "sparkles"
        }
    }
}
