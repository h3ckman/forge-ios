// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// What the app says about the printer a G-code file was made for, since it's right for no other.
/// The printer is as `SliceRecord.printer(ofGCodeAt:)` names it, or nil when nothing says.
enum MadeForText {
    /// With Export and Share.
    static func exportNote(_ printer: String?) -> String {
        guard let printer else {
            return String(localized: "Check that this file was made for your printer before you copy it to an SD card or USB stick.", table: "Shared",
                          comment: "With Export G-code, when nothing says which printer the file is for")
        }
        return String(localized: "Made for \(printer). Copy the file to its SD card or USB stick.", table: "Shared",
                      comment: "With Export G-code; the printer, as the slicer names it")
    }

    /// In Before Printing, beside "Made for".
    static func printer(_ printer: String?) -> String {
        printer ?? String(localized: "Not known", table: "Shared", comment: "Before Printing, beside Made for: nothing says which printer the file is for")
    }
}
