// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI

/// How a shared category looks on its tile (forge `catalog/categories.json`): a symbol and a
/// piece of generated art. Discover, Search and Generators draw the same tile for the same id.
enum CategoryLook {
    /// The symbol and art for a category id; an id the table doesn't know gets the default.
    static func look(_ id: String) -> (systemImage: String, art: ArtRecipe) {
        let (symbol, motif, color): (String, ArtMotif, IdentityColor) = switch id {
        case "calibration": ("ruler", .rectilinear, .orange)
        case "parts": ("gearshape.2", .frame, .blue)
        case "household": ("house", .honeycomb, .teal)
        case "tools": ("wrench.and.screwdriver", .hotend, .red)
        case "gadgets": ("iphone.gen3", .wireframe, .indigo)
        case "toys-and-games": ("gamecontroller", .dice, .purple)
        case "learning": ("graduationcap", .contours, .green)
        case "art": ("paintpalette", .waves, .pink)
        case "hobby": ("puzzlepiece", .hexMap, .mint)
        case "fashion": ("tshirt", .truchet, .brown)
        default: ("square.grid.2x2", .gyroid, .graphite)
        }
        return (symbol, ArtRecipe(motif: motif, seed: seed(id), color: color))
    }

    /// FNV-1a over the id's UTF-8, fixed for good, so a tile keeps its picture across launches
    /// and versions (`hashValue` changes with every launch).
    static func seed(_ id: String) -> UInt64 {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in id.utf8 {
            hash ^= UInt64(byte)
            hash &*= 0x0000_0100_0000_01b3
        }
        return hash
    }
}
