// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ProjectStore

/// A G-code file opened from Files or from Library, for the G-code viewer.
struct OpenedGCode: Identifiable, Equatable {
    let url: URL
    /// The Library folder it's in, whose security scope reaches it; `nil` for a file another
    /// app handed over (its own URL carries the scope).
    let location: ProjectLocation?
    /// What the viewer calls it, and the file when it leaves the app.
    let name: String
    var id: URL { url }

    /// A file another app handed over keeps its own name.
    init(url: URL) {
        self.url = url
        location = nil
        name = url.lastPathComponent
    }

    /// A Library file; `name` is `ProjectsStore.leavingName(of:)`.
    init(url: URL, location: ProjectLocation, name: String) {
        self.url = url
        self.location = location
        self.name = name
    }
}
