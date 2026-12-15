// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

#if os(iOS)
public extension ToolbarContent {
    /// Marks a toolbar item as the source a zoom transition grows from: Add opening its sheet
    /// out of the + in the bar. The toolbar's counterpart of `View.zoomSource(id:in:)`; pair it
    /// with `zoomTransition(from:in:)` on the sheet's content. iOS only: macOS has no zoom.
    func zoomSource(id: some Hashable, in namespace: Namespace.ID) -> some ToolbarContent {
        matchedTransitionSource(id: id, in: namespace)
    }
}
#endif
