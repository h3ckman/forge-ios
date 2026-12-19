// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// Every search kept on this device, newest first, from the landing's See All: a tap searches it
/// again, a swipe forgets one, Clear forgets them all.
struct SearchRecentsListView: View {
    @Binding var text: String
    @AppStorage(SearchRecents.key) private var recents = SearchRecents()
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            ForEach(recents.all, id: \.self) { query in
                Button {
                    text = query
                    dismiss()
                } label: {
                    Label { Text(verbatim: query) } icon: { Image(systemName: "clock.arrow.circlepath") }
                }
                .tint(.primary)
                .swipeActions {
                    Button(role: .destructive) {
                        recents.remove(query)
                    } label: {
                        Label { Text("Remove", tableName: "Search", comment: "Recent searches: forgets one search") } icon: {
                            Image(systemName: "trash")
                        }
                    }
                }
            }
        }
        .overlay {
            if recents.isEmpty {
                ContentUnavailableView {
                    Label { Text("No Recent Searches", tableName: "Search", comment: "Recent searches: none kept") } icon: {
                        Image(systemName: "clock.arrow.circlepath")
                    }
                } description: {
                    Text("Searches you open stay here, on this device only.", tableName: "Search",
                         comment: "Recent searches: none kept; where they're kept")
                }
            }
        }
        .navigationTitle(Text("Recent Searches", tableName: "Search", comment: "Recent searches: the page's title"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    recents.clear()
                } label: {
                    Text("Clear", tableName: "Search", comment: "Recent searches: forgets them all")
                }
                .disabled(recents.isEmpty)
                .accessibilityIdentifier("search.recents.clear-all")
            }
        }
        .accessibilityIdentifier("search.recents")
    }
}
