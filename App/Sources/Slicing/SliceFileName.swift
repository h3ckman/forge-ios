// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// The name G-code has when it leaves the app: shared, saved, uploaded or printed. On disk every
/// slice is `model.gcode`, in a folder that says when and how it was made.
enum SliceFileName {
    /// A slice's name: the model, then its folder's name without the date
    /// ("Hook_orcaslicer-2.5.3_0.20-standard_generic-pla.gcode"). A long model's name is
    /// shortened, so that the whole fits in a file name's 255 bytes, and what no file name may have
    /// (a slash or a backslash, a dot in front) is replaced or left out.
    static func gcode(title: String, sliceFolder: String) -> String {
        let made = sliceFolder.drop { $0 != "_" }.dropFirst()
        let rest = "_\(made).gcode"
        var name = String(title.drop { $0 == "." || $0.isWhitespace }.map { $0 == "/" || $0 == "\\" ? "-" : $0 })
        while !name.isEmpty, name.utf8.count + rest.utf8.count > 255 { name.removeLast() }
        return name + rest
    }

    /// The name for the G-code file at `url` in Library: a slice's is the one it had on the plate,
    /// from the `title` in its record. A record without one leaves the folders to go by: `project`,
    /// or the folder it was sliced in. Any other file keeps its name, and `project` isn't asked for.
    static func leaving(_ url: URL, title: String?, project: @autoclosure () -> String?) -> String {
        guard isSlice(url) else { return url.lastPathComponent }
        let folder = url.deletingLastPathComponent()
        if let title {
            // " 2" only tells apart folders made in the same minute (`SliceDestination.save`).
            return gcode(title: title, sliceFolder: String(folder.lastPathComponent.prefix { $0 != " " }))
        }
        let guess = project() ?? folder.deletingLastPathComponent().deletingLastPathComponent().lastPathComponent
        return gcode(title: guess, sliceFolder: folder.lastPathComponent)
    }

    /// Whether the file is one the app sliced: `slices/<when>_…/model.gcode`.
    static func isSlice(_ url: URL) -> Bool {
        let folder = url.deletingLastPathComponent()
        return url.lastPathComponent == "model.gcode" && folder.deletingLastPathComponent().lastPathComponent == "slices"
            && folder.lastPathComponent.contains(/^\d{4}-\d{2}-\d{2}T\d{4}_./)
    }
}
