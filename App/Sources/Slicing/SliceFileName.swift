// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// The name G-code has when it leaves the app: shared, saved, uploaded or printed. On disk every
/// slice is `model.gcode`, in a folder that says when and how it was made.
enum SliceFileName {
    /// A slice's name: the model, then its folder's name without the date
    /// ("Hook_orcaslicer-2.5.3_0.20-standard_generic-pla.gcode"). A long model's name is
    /// shortened, so that the whole fits in a file name's 255 bytes.
    static func gcode(title: String, sliceFolder: String) -> String {
        let made = sliceFolder.drop { $0 != "_" }.dropFirst()
        let rest = "_\(made).gcode"
        var name = title.replacingOccurrences(of: "/", with: "-")
        while !name.isEmpty, name.utf8.count + rest.utf8.count > 255 { name.removeLast() }
        return name + rest
    }

    /// The name for the G-code file at `url` in Library, whose project is `project`: a slice's own
    /// name, titled with the folder it was sliced in when it has no project; any other file keeps
    /// its name, and `project` isn't asked for.
    static func leaving(_ url: URL, project: @autoclosure () -> String?) -> String {
        guard url.lastPathComponent == "model.gcode" else { return url.lastPathComponent }
        let folder = url.deletingLastPathComponent()
        let slices = folder.deletingLastPathComponent()
        guard slices.lastPathComponent == "slices",
              folder.lastPathComponent.contains(/^\d{4}-\d{2}-\d{2}T\d{4}_./) else { return url.lastPathComponent }
        let title = project() ?? slices.deletingLastPathComponent().lastPathComponent
        return gcode(title: title, sliceFolder: folder.lastPathComponent)
    }
}
