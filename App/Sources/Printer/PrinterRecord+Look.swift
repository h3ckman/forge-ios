// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import Foundation
import PrinterKit

/// A printer's look as the kit draws it: the person's own pick from its record, or the look
/// its name suggests (forge-ios `docs/conventions/ui-style.md` rules 32 and 36: it tells
/// printers apart, and never stands in for the accent).
extension PrinterRecord {
    var touch: PersonalTouch { PersonalTouch(look: look, name: name) }
}

extension PersonalTouch {
    /// The record's look over the one the name suggests: each part the person picked wins, and
    /// a part this version doesn't know keeps the name's.
    init(look: PrinterRecord.Look?, name: String) {
        var touch = PersonalTouch.suggested(for: name)
        if let color = look?.color.flatMap(IdentityColor.init(rawValue:)) { touch = touch.recolored(color) }
        if let symbol = look?.symbol, !symbol.isEmpty { touch = touch.withSymbol(symbol) }
        if let hero = look?.hero.flatMap({ PersonalTouch.hero(from: $0, color: touch.color) }) { touch = touch.withHero(hero) }
        self = touch
    }

    /// The look to save in a printer's record.
    var look: PrinterRecord.Look {
        PrinterRecord.Look(color: color.rawValue, symbol: symbol, hero: Self.string(for: hero))
    }

    /// `"color"`, `"photo"`, or `"art:<motif>:<seed>"`.
    private static func string(for hero: Hero) -> String {
        switch hero {
        case .color: "color"
        case .photo: "photo"
        case .art(let recipe): "art:\(recipe.motif.rawValue):\(recipe.seed)"
        }
    }

    private static func hero(from string: String, color: IdentityColor) -> Hero? {
        switch string {
        case "color": return .color
        case "photo": return .photo
        default:
            let parts = string.split(separator: ":")
            guard parts.count == 3, parts[0] == "art", let motif = ArtMotif(rawValue: String(parts[1])),
                  let seed = UInt64(parts[2]) else { return nil }
            return .art(ArtRecipe(motif: motif, seed: seed, color: color))
        }
    }
}
