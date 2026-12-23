// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import Testing
import UIKit
@testable import Gallery

/// The matrix's two cases that iOS's own UI used to decide (h3ckman/forge-ios#381): the Photos
/// sheet draws a stand-in for iOS's picker, which runs out of process and shows a first-run
/// banner on a new simulator; and the toolbar's confirmation dialog, which lands at the top left
/// in about half the runs instead of beside its button (h3ckman/forge-ios#444).
@Suite("System UI in the matrix", .serialized) @MainActor struct SystemUISnapshotTests {
    @Test("The Photos sheet draws a stand-in, not iOS's own picker")
    func photosSheetStandIn() async throws {
        let snapshot = SnapshotCase(entry: "native.photo-file-pickers", variant: "photos-sheet", state: .full,
                                    environment: .iPhoneLightSystem)
        var presented: [String] = []
        _ = try await GallerySnapshotTests.draw(snapshot) { window in
            presented = GallerySnapshotTests.presented(in: window).flatMap(Self.names)
        }
        #expect(!presented.isEmpty, "nothing was presented")
        #expect(!presented.contains { $0.hasPrefix("PH") }, "iOS's picker was presented: \(presented)")
    }

    /// A controller's type and its children's, which is where iOS's picker sits in SwiftUI's sheet.
    private static func names(_ controller: UIViewController) -> [String] {
        ["\(type(of: controller))"] + controller.children.flatMap(names)
    }

    @Test("The toolbar's confirmation dialog is drawn beside its button")
    func toolbarDialogAnchored() async throws {
        let snapshot = SnapshotCase(entry: "native.confirmation-dialogs", variant: "toolbar", state: .full,
                                    environment: .iPhoneLightSystem)
        var anchored = false
        var seen = ""
        _ = try await GallerySnapshotTests.draw(snapshot) { window in
            anchored = GallerySnapshotTests.dialogIsAtTheBottom(in: window)
            seen = GallerySnapshotTests.presented(in: window).map {
                "\(type(of: $0)) in \($0.view.window === window ? "the window" : "another window") at \($0.view.convert($0.view.bounds, to: nil))"
            }.joined(separator: "; ")
        }
        withKnownIssue("Lands at the top left in about half the runs: h3ckman/forge-ios#444", isIntermittent: true) {
            #expect(anchored, "the dialog was drawn before it was anchored to the toolbar's button: \(seen)")
        }
    }
}
