// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// Under the items: the folders still being read, or why the last read stopped short, with
/// Try Again.
struct LibraryReadingStatusView: View {
    let store: ProjectsStore

    var body: some View {
        if store.isRefreshing, !store.unreadFolders.isEmpty {
            Label {
                Text(store.unreadFolders.count == 1
                     ? "Reading \(store.unreadFolders[0])…"
                     : "Reading \(store.unreadFolders.count) more folders…")
            } icon: {
                ProgressView()
            }
            .foregroundStyle(.secondary)
        } else if let notice = store.notice {
            VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                Text(notice).font(.callout).foregroundStyle(.secondary)
                Button("Try Again", systemImage: "arrow.clockwise") { Task { await store.refresh(force: true) } }
                    .actionButton(.secondary)
            }
        }
    }
}
