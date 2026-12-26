// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import ProjectFormat
import ProjectStore
import SwiftUI

/// Continue, on the page of a project that's a saved draft: opens it in Create. When Create
/// holds a draft that isn't saved, a dialog on the button asks what to do with that one first
/// (UI-21).
struct LibraryContinueDraftButtonView: View {
    let project: URL
    let store: ProjectsStore
    let opener: LibraryDraftOpener
    /// The page's one filled button (UI-23), or bordered under Print….
    let isMain: Bool
    @Environment(CreateFlow.self) private var flow
    @Environment(AppRouter.self) private var router

    var body: some View {
        @Bindable var opener = opener
        Button {
            Task { await opener.open(project, at: store.location(of: project), in: flow, router: router) }
        } label: {
            Group {
                if opener.isOpening {
                    Label { Text("Opening…", tableName: "Library", comment: "Project page: Continue while the draft is read") } icon: { ProgressView() }
                } else {
                    Label { Text("Continue", tableName: "Library", comment: "Project page: opens a saved draft in Create") } icon: { Image(systemName: "square.and.pencil") }
                }
            }
            .frame(maxWidth: .infinity)
        }
        .actionButton(isMain ? .primary : .secondary, fillsWidth: true)
        .disabled(opener.isOpening)
        .accessibilityHint(Text("Opens the draft in Create to finish it", tableName: "Library", comment: "Project page: Continue's hint"))
        .accessibilityIdentifier("library.project.continue")
        .confirmationDialog(Text("Save the draft in Create first?", tableName: "Library", comment: "Project page: Continue, when Create holds another draft, title"),
                            isPresented: $opener.asksAboutDraft, titleVisibility: .visible) {
            Button(role: .destructive) {
                opener.discardFirst(in: flow, router: router)
            } label: {
                Text("Discard Draft", tableName: "Library", comment: "Project page: lets the draft in Create go")
            }
            Button {
                Task { await opener.saveFirst(to: store.saveLocation, in: flow, router: router) }
            } label: {
                Text("Save Draft", tableName: "Library", comment: "Project page: saves the draft in Create, then opens this one")
            }
        } message: {
            Text("Create has a draft that isn’t saved, and this one takes its place.", tableName: "Library",
                 comment: "Project page: Continue, when Create holds another draft")
        }
    }
}

#if DEBUG
#Preview("Continue") {
    List {
        LibraryContinueDraftButtonView(project: .temporaryDirectory, store: .shared, opener: LibraryDraftOpener(), isMain: true)
        LibraryContinueDraftButtonView(project: .temporaryDirectory, store: .shared, opener: LibraryDraftOpener(), isMain: false)
    }
    .environment(CreateFlow())
    .environment(AppRouter.shared)
}
#Preview("Continue · AX5") {
    List {
        LibraryContinueDraftButtonView(project: .temporaryDirectory, store: .shared, opener: LibraryDraftOpener(), isMain: true)
    }
    .environment(CreateFlow())
    .environment(AppRouter.shared)
    .dynamicTypeSize(.accessibility5)
}
#endif
