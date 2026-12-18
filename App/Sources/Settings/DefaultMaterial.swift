// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// The materials Settings › Printing Defaults offers for a new plate, by the name a filament
/// profile carries (`ProfileMatching`). None chosen means the printer's loaded material.
enum DefaultMaterial {
    static let choices = ["PLA", "PETG", "ABS", "ASA", "TPU"]
}
