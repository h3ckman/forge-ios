// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

extension AppRouter {
    /// The query another tab sent with Search Everywhere (`searchQuery`), cleared once taken so
    /// it fills the field once.
    func takeSearchQuery() -> String? {
        guard let text = searchQuery else { return nil }
        searchQuery = nil
        return text
    }
}
