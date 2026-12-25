// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// The name G-code has when it leaves the app: shared, saved, uploaded or printed.
enum SliceFileName {
    /// The name for the G-code file at `url` in Library, whose project is `project`.
    static func leaving(_ url: URL, project: String?) -> String {
        url.lastPathComponent
    }
}
