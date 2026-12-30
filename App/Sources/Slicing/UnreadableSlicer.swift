// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import SlicerKit

/// A slicer whose profiles couldn't be read: the plate names it, and goes on with another.
struct UnreadableSlicer: Sendable, Hashable, Identifiable {
    /// What went wrong, as far as a problem report may say: an error's own words can hold paths.
    enum Problem: Sendable, CaseIterable {
        /// The slicer can't run here.
        case unavailable
        /// The slicer refused to read them.
        case engine
        /// It has no printers.
        case empty
        case other

        init(_ error: any Error) {
            self = switch error {
            case SlicingSession.Error.engineUnavailable: .unavailable
            case SlicingSession.Error.engine: .engine
            case WorkspaceModel.ProfilesError.none: .empty
            default: .other
            }
        }
    }

    let id: String
    let name: String
    let problem: Problem

    var message: String {
        String(localized: "\(name)'s settings couldn't be read.", table: "Plate",
               comment: "Plate: where the Slicer menu is, and as the question when no other slicer knows the printer; the slicer's name")
    }
}
