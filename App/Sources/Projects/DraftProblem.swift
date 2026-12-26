// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ProjectFormat
import ProjectStore

/// Plain words for what stops a saved draft from opening or being saved: what happened, and
/// what to do next. Other errors, a full disk among them, keep the system's words.
enum DraftProblem {
    /// Why the draft in Create can't make way for another yet.
    enum Failure: Error {
        case photosArriving, busy
    }

    static func message(for error: any Error) -> String {
        switch error {
        case let error as SavedCapture.ReadError: message(for: error)
        case ProjectWriter.WriteError.changedElsewhere:
            String(localized: "The draft in Library has changed since you opened it, perhaps on another device, so nothing was saved over it. Your changes are still in Create.",
                   table: "Create", comment: "Create: saving a continued draft, whose project changed since")
        case ProjectWriter.WriteError.projectMissing:
            String(localized: "The project this draft came from isn’t in Library any more. Your changes are still in Create.",
                   table: "Create", comment: "Create: saving a continued draft, whose project was deleted or moved")
        case Failure.photosArriving:
            String(localized: "Photos are still being added to the draft in Create. Try again once they’re in.",
                   table: "Create", comment: "Create and Library's Continue: the draft can't be saved or made yet")
        case Failure.busy:
            String(localized: "The draft in Create is still being saved. Try again in a moment.",
                   table: "Create", comment: "Library's Continue: Create is saving or making its draft")
        default: error.localizedDescription
        }
    }

    private static func message(for error: SavedCapture.ReadError) -> String {
        switch error {
        case .noCapture:
            String(localized: "There’s no draft in this project any more.",
                   table: "Library", comment: "Project page: Continue found no draft")
        case .unreadable:
            String(localized: "The draft’s file, capture.json, can’t be read. Nothing in the project was changed.",
                   table: "Library", comment: "Project page: Continue couldn't read the draft")
        case .newerVersion:
            String(localized: "This draft was made with a newer version of Thingforge. Update Thingforge to continue it here.",
                   table: "Library", comment: "Project page: Continue on a draft this version can't keep whole")
        case .inCloudOnly:
            String(localized: "Some of this draft’s files are still only in iCloud. Download the project in the Files app, then try again.",
                   table: "Library", comment: "Project page: Continue on a draft that isn't all on this device")
        case .missingFile(let file):
            String(localized: "This draft’s file “\(file)” is missing from the project, so the draft can’t be opened whole.",
                   table: "Library", comment: "Project page: Continue on a draft with a file missing")
        }
    }
}
