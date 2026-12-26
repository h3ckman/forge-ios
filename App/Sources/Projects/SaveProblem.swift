// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ProjectStore

/// What went wrong with a draft, for Create's alerts.
struct SaveProblem: Equatable {
    let message: String
    /// The project a continued draft came from changed or is gone, so the draft can still be
    /// saved as a new one.
    let offersNewProject: Bool

    init(message: String) {
        self.message = message
        offersNewProject = false
    }

    init(_ error: any Error) {
        message = DraftProblem.message(for: error)
        offersNewProject = switch error {
        case ProjectWriter.WriteError.changedElsewhere, ProjectWriter.WriteError.projectMissing: true
        default: false
        }
    }
}
