// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Sampo3DGeometry

/// A finding from the geometry core in words people read: the core sends a key and its
/// arguments (`GeneratorFinding`), and the app words it, with numbers in the person's units.
enum GeneratorFindingMessage {
    /// The sentence for `finding`, about `field` when it names one.
    static func text(for finding: GeneratorFinding, field: GeneratorField?, units: DisplayUnits) -> String {
        let number = { (name: String) in finding.arguments[name]?.number }
        switch finding.key {
        case "values.below_minimum":
            guard let minimum = number("minimum") else { break }
            return String(localized: "Use at least \(amount(minimum, field: field, units: units)).", table: "Create",
                          comment: "Generator editor: a value below the setting's smallest")
        case "values.above_maximum":
            guard let maximum = number("maximum") else { break }
            return String(localized: "Use at most \(amount(maximum, field: field, units: units)).", table: "Create",
                          comment: "Generator editor: a value above the setting's largest")
        case "values.off_step":
            guard let step = number("step") else { break }
            return String(localized: "Use steps of \(amount(step, field: field, units: units)).", table: "Create",
                          comment: "Generator editor: a value between the setting's steps")
        case "values.too_short", "text.empty":
            return String(localized: "Type the text to print.", table: "Create", comment: "Generator editor: the text is empty")
        case "values.too_long":
            guard let maximum = number("maximum") else { break }
            return String(localized: "Use at most \(Int(maximum)) characters.", table: "Create",
                          comment: "Generator editor: the text is longer than the setting allows")
        case "values.missing":
            return String(localized: "This setting needs a value.", table: "Create", comment: "Generator editor: a setting left empty")
        case "values.not_an_option", "text.unknown_font", "text.bad_font_id":
            return String(localized: "Choose one of the options.", table: "Create", comment: "Generator editor: a value that isn't one of the choices")
        case "text.missing_glyphs":
            let characters = finding.arguments["characters"]?.string ?? ""
            return String(localized: "This font can’t draw \(characters). Try another font.", table: "Create",
                          comment: "Generator editor: characters the font has no letters for")
        case "text.multiple_lines":
            return String(localized: "Use one line of text.", table: "Create", comment: "Generator editor: the text has line breaks")
        case "text.thin_strokes":
            return String(localized: "Some strokes are thin and may not print well. Try bigger letters or a bolder font.", table: "Create",
                          comment: "Generator editor: a warning that parts of the letters are thin")
        case "name-plate.cut_too_deep":
            guard let maximum = number("maximum") else { break }
            return String(localized: "Cut the letters at most \(amount(maximum, field: field, units: units)) deep, or make the plate thicker.",
                          table: "Create", comment: "Generator editor: cut-in letters deeper than the plate allows")
        case "spacer.hole_too_wide", "basic-shape.hole_too_wide":
            guard let maximum = number("maximum"), let smallerBy = number("smaller_by") else { break }
            return String(localized: "Make the hole at most \(units.length(maximum)) wide: \(units.length(smallerBy)) smaller than the outside, so the wall holds.",
                          table: "Create", comment: "Generator editor: a hole too wide for the part's outside")
        case "round-holder.too_shallow":
            guard let minimum = number("minimum") else { break }
            return String(localized: "Make it at least \(units.length(minimum)) tall, so there's room inside above its floor.", table: "Create",
                          comment: "Generator editor: a round holder too short for its floor and wall")
        case "box-with-lid.no_room_for_lip":
            guard let minimum = number("minimum") else { break }
            return String(localized: "Make the inside at least \(units.length(minimum)) wide and deep, so the lid's lip fits.", table: "Create",
                          comment: "Generator editor: a box too small inside for its lid's lip")
        case "parts.larger_than_bed":
            return String(localized: "It’s bigger than your printer’s bed.", table: "Create",
                          comment: "Generator editor: a warning that the part doesn't fit the printer")
        default:
            break
        }
        return String(localized: "Thingforge can’t make this with these settings. Try changing them.", table: "Create",
                      comment: "Generator editor: a problem the app has no words of its own for")
    }

    /// A number as the field shows it: a length in the person's unit, degrees, or plain.
    private static func amount(_ value: Double, field: GeneratorField?, units: DisplayUnits) -> String {
        guard case .number(_, _, _, let unit, _)? = field?.kind else { return value.formatted() }
        switch unit {
        case .millimeters: return units.length(value)
        case .degrees: return value.formatted() + "°"
        case .percent: return (value / 100).formatted(.percent)
        case .none: return value.formatted()
        }
    }
}
