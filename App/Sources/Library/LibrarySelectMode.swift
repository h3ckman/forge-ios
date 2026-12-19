// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// Select mode for Library (UI-12), as the kit's `selectMode` draws it, with Select where the
/// page wants it: leading on the tab's root, where Messages keeps Edit (Alex, 2026-12-18), and
/// trailing on pushed pages, whose leading end is Back. While selecting, the title is the
/// count, Select All and the check take the bar, the tab bar steps aside, and the actions sit
/// in the bottom bar, waking once something is selected. It binds the page's edit mode, so a
/// `List(selection:)` in it shows its checks.
///
/// App-side until ForgeUI has it (kit gap): the kit's `selectMode` always puts Select trailing.
struct LibrarySelectMode<Actions: View>: ViewModifier {
    @Binding var isSelecting: Bool
    let selected: Int
    let total: Int
    let title: Text
    let selectPlacement: ToolbarItemPlacement
    let selectAll: () -> Void
    let deselectAll: () -> Void
    let actions: () -> Actions
    @State private var editMode: EditMode = .inactive

    func body(content: Content) -> some View {
        content
            .environment(\.editMode, $editMode)
            .onChange(of: isSelecting, initial: true) { _, selecting in editMode = selecting ? .active : .inactive }
            .onChange(of: editMode.isEditing) { _, editing in isSelecting = editing }
            .navigationTitle(isSelecting ? countTitle : title)
            .toolbar {
                if isSelecting {
                    ToolbarItem(placement: .topBarLeading) {
                        Button {
                            selected == total ? deselectAll() : selectAll()
                        } label: {
                            selected == total && total > 0 ? Text("Deselect All") : Text("Select All")
                        }
                        .disabled(total == 0)
                        .accessibilityIdentifier("library.select.all")
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button(role: .confirm) { isSelecting = false }
                            .accessibilityIdentifier("library.select.done")
                    }
                    ToolbarItemGroup(placement: .bottomBar) {
                        actions().disabled(selected == 0)
                    }
                } else {
                    ToolbarItem(placement: selectPlacement) {
                        Button("Select") { isSelecting = true }
                            .disabled(total == 0)
                            .accessibilityIdentifier("library.select")
                    }
                }
            }
            .toolbarVisibility(isSelecting ? .hidden : .automatic, for: .tabBar)
            .sensoryFeedback(.selection, trigger: selected)
    }

    private var countTitle: Text {
        selected == 0 ? Text("Select Items") : Text("\(selected) Selected")
    }
}
