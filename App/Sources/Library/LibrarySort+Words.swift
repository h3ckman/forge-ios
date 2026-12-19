// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

extension LibrarySort {
    /// The one order each field sorts in, as the Sort By option's subtitle.
    var order: LocalizedStringResource {
        switch self {
        case .name: "A to Z"
        case .lastTouched, .dateAdded: "Newest First"
        case .kind: "Folders, Projects, Models, G-code"
        case .size: "Largest First"
        }
    }

    var systemImage: String {
        switch self {
        case .name: "textformat"
        case .lastTouched: "clock"
        case .dateAdded: "calendar"
        case .kind: "square.grid.2x2"
        case .size: "internaldrive"
        }
    }
}
