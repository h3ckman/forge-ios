// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

extension LibraryScope {
    /// The kind in the glossary's words (All · Models · G-code · Scans), for the rebuilt Library;
    /// `title` keeps today's words for the old views.
    var libraryTitle: LocalizedStringResource {
        switch self {
        case .all: "All"
        case .models: "Models"
        case .prints: "G-code"
        case .captures: "Scans"
        }
    }

    var systemImage: String {
        switch self {
        case .all: "square.grid.2x2"
        case .models: "cube"
        case .prints: "doc.text"
        case .captures: "camera.viewfinder"
        }
    }

    /// What a kind with nothing in it says.
    var emptyTitle: LocalizedStringResource {
        switch self {
        case .all: "Nothing Here Yet"
        case .models: "No Models"
        case .prints: "No G-code"
        case .captures: "No Scans"
        }
    }
}
