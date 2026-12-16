// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// What a filtered collection shows when its filters leave nothing: which filters are on, and
/// Clear Filters (`docs/conventions/ui.md` rules 22 and 23). With a search among the filters, pass
/// `searching: true` for the search symbol and put the search words first in `filters`.
public struct FilteredEmptyState: View {
    private let title: Text
    private let filters: [Text]
    private let searching: Bool
    private let clearTitle: Text
    private let clear: () -> Void

    public init(title: Text, filters: [Text], searching: Bool = false, clearTitle: Text, clear: @escaping () -> Void) {
        self.title = title
        self.filters = filters
        self.searching = searching
        self.clearTitle = clearTitle
        self.clear = clear
    }

    public var body: some View {
        ContentUnavailableView {
            Label { title.textRole(.header) } icon: {
                Image(systemName: searching ? "magnifyingglass" : "line.3.horizontal.decrease.circle")
            }
        } description: {
            filters.dropFirst().reduce(filters.first ?? Text(verbatim: "")) { sum, filter in
                Text("\(sum) · \(filter)")
            }
            .textRole(.body)
        } actions: {
            Button(action: clear) { clearTitle.textRole(.button) }.actionButton(.secondary)
        }
    }
}
