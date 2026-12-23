// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ProjectStore

/// A G-code file opened from Files or from Library, for the G-code viewer.
struct OpenedGCode: Identifiable, Equatable {
    let url: URL
    /// The Library folder it's in, whose security scope reaches it; `nil` for a file another
    /// app handed over (its own URL carries the scope).
    var location: ProjectLocation?
    var id: URL { url }
}
