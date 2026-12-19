// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

extension View {
    /// Library's select mode, with Select at `selectPlacement` (`LibrarySelectMode`).
    func librarySelectMode<Actions: View>(_ isSelecting: Binding<Bool>, selected: Int, total: Int, title: Text,
                                          selectPlacement: ToolbarItemPlacement,
                                          selectAll: @escaping () -> Void, deselectAll: @escaping () -> Void,
                                          @ViewBuilder actions: @escaping () -> Actions) -> some View {
        modifier(LibrarySelectMode(isSelecting: isSelecting, selected: selected, total: total, title: title,
                                   selectPlacement: selectPlacement, selectAll: selectAll, deselectAll: deselectAll,
                                   actions: actions))
    }
}
