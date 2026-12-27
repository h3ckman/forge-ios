// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ProjectFormat
import ProjectStore

extension [SliceProvenance.Profile] {
    /// The printer the slice was made for, as the slicer names it.
    var printerName: String? { first { $0.kind == "printer" }?.name }
}

extension SliceResult {
    /// The printer it was made for, as the slicer names it; nil when the slicer doesn't say.
    var printerName: String? { provenance?.profiles.printerName }
}

extension SliceRecord {
    /// The printer that the G-code at `gcode` was made for, from the record beside it: the slicer's
    /// name for it, else the saved printer's. `nil` when there's no record of this file.
    static func printer(ofGCodeAt gcode: URL) -> String? {
        guard let data = try? Data(contentsOf: url(besideGCodeAt: gcode)),
              let made = try? JSONDecoder.forge.decode(MadeFor.self, from: data),
              made.gcode == gcode.lastPathComponent else { return nil }
        return made.profiles?.printerName ?? made.printer?.name
    }

    /// The same for a file in Library: its record may still have to come from iCloud, so read it
    /// after what matters more than who the file is for.
    static func printer(ofGCodeAt gcode: URL, in location: ProjectLocation) async -> String? {
        try? await FolderAccess.read(url(besideGCodeAt: gcode), in: location) { _ in printer(ofGCodeAt: gcode) }
    }

    static func url(besideGCodeAt gcode: URL) -> URL {
        gcode.deletingLastPathComponent().appending(path: fileName)
    }

    /// The part of the record that says who a slice is for, so an older record without the rest reads too.
    private struct MadeFor: Decodable {
        struct Printer: Decodable { var name: String }
        var profiles: [SliceProvenance.Profile]?
        var printer: Printer?
        var gcode: String
    }
}
