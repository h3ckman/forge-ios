// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Observation
import ProjectFormat
import ProjectStore

/// Continue on a saved draft's page: reads the draft, asks first when Create holds one that
/// isn't saved, then opens it in Create (forge-ios#473). The project is only read (forge D-12).
@MainActor @Observable
final class LibraryDraftOpener {
    /// The draft is being read, or the one in Create saved.
    private(set) var isOpening = false
    /// Create holds a draft that isn't saved: the dialog asks what to do with it.
    var asksAboutDraft = false
    /// Why the draft wasn't opened.
    var error: String?

    /// Whether `project` is a draft to continue: a capture, and no model yet.
    static func offersContinue(_ project: Project, details: ProjectDetails?) -> Bool { false }

    func open(_ project: URL, at location: ProjectLocation, in flow: CreateFlow, router: AppRouter) async {}

    /// Save Draft, in the dialog: Create's draft is saved to `location`, or where it came from.
    func saveFirst(to location: ProjectLocation, in flow: CreateFlow, router: AppRouter) async {}

    /// Discard Draft, in the dialog.
    func discardFirst(in flow: CreateFlow, router: AppRouter) {}
}
