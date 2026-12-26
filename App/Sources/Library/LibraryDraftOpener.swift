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
    /// The draft read, waiting for the dialog's answer.
    @ObservationIgnored private var waiting: CaptureSession?

    /// Whether `project` is a draft to continue: a capture, and no model yet.
    static func offersContinue(_ project: Project, details: ProjectDetails?) -> Bool {
        project.modelCount == 0 && details?.holdsCapture == true
    }

    /// Opens the draft in `project`, or asks first (`asksAboutDraft`). The draft already in
    /// Create is gone back to as it is.
    func open(_ project: URL, at location: ProjectLocation, in flow: CreateFlow, router: AppRouter) async {
        guard !isOpening else { return }
        isOpening = true
        defer { isOpening = false }
        forget()
        do {
            guard !flow.isBusy else { throw DraftProblem.Failure.busy }
            let draft = try await Self.read(project, at: location, tier: flow.session.tier)
            // A save can have started in Create during the read.
            guard !flow.isBusy else {
                draft.discardStaging()
                throw DraftProblem.Failure.busy
            }
            if let here = flow.session.saved, let read = draft.saved, here.isSame(as: read) {
                draft.discardStaging()
                flow.returnToDraft()
                router.tab = .create
            } else if flow.session.hasUnsavedChanges {
                waiting = draft
                asksAboutDraft = true
            } else {
                flow.open(draft: draft)
                router.tab = .create
            }
        } catch {
            self.error = DraftProblem.message(for: error)
        }
    }

    /// Save Draft, in the dialog: Create's draft is saved to `location`, or where it came from,
    /// then the other opens. When it can't be saved, it stays in Create.
    func saveFirst(to location: ProjectLocation, in flow: CreateFlow, router: AppRouter) async {
        guard let draft = waiting else { return }
        waiting = nil
        isOpening = true
        defer { isOpening = false }
        do {
            try await flow.putDraftAway(to: location)
            flow.open(draft: draft)
            router.tab = .create
        } catch {
            draft.discardStaging()
            self.error = DraftProblem.message(for: error)
        }
    }

    /// Discard Draft, in the dialog: Create's draft goes, and the other opens. One being saved
    /// stays: its files are still being copied.
    func discardFirst(in flow: CreateFlow, router: AppRouter) {
        guard !flow.isBusy else {
            forget()
            error = DraftProblem.message(for: DraftProblem.Failure.busy)
            return
        }
        guard let draft = waiting else { return }
        waiting = nil
        flow.open(draft: draft)
        router.tab = .create
    }

    /// Lets go of a draft whose dialog was cancelled.
    func forget() {
        waiting?.discardStaging()
        waiting = nil
    }

    private static func read(_ project: URL, at location: ProjectLocation, tier: AITier) async throws -> CaptureSession {
        let staging = CaptureSession.newStaging()
        let saved = try await SavedCapture.newest(in: project, at: location, copyingTo: staging)
        // A shape this version doesn't have would be lost on the next save.
        if let shape = saved.record.partShape, PartShape(rawValue: shape) == nil {
            try? FileManager.default.removeItem(at: staging)
            throw SavedCapture.ReadError.newerVersion
        }
        return CaptureSession(continuing: saved, staging: staging, tier: tier)
    }
}
