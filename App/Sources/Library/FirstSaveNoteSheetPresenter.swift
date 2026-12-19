// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// Shows `FirstSaveNoteSheetView` at a medium detent when a save makes it due. Attached once,
/// at the root, so every saver gets it. Closing it any way puts it away for good, as Keep on
/// This Device does.
struct FirstSaveNoteSheetPresenter: ViewModifier {
    let store: ProjectsStore
    @State private var isPresented = false

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $isPresented) {
                FirstSaveNoteSheetView(store: store)
                    .presentationDetents([.medium])
                    .presentationDragIndicator(.visible)
            }
            .onChange(of: store.firstSaveNoteDue, initial: true) { _, due in isPresented = due }
            .onChange(of: isPresented) { _, shown in
                if !shown, store.firstSaveNoteDue { store.dismissFirstSaveNote() }
            }
    }
}
