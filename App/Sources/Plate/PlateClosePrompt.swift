// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// *Save this plate?* when the plate closes with unsaved changes: Save Plate keeps it (it waits
/// under Continue in Library), Discard closes it, Cancel stays. A plate that couldn't be saved
/// says why, and can still close.
struct PlateClosePrompt: ViewModifier {
    @Binding var isPresented: Bool
    let objectCount: Int
    @Binding var error: String?
    let save: () -> Void
    let discard: () -> Void

    /// Closing asks first only when something on the plate isn't saved.
    @MainActor static func asks(beforeClosing model: WorkspaceModel) -> Bool { model.hasUnsavedChanges }

    func body(content: Content) -> some View {
        content
            .alert(Text("Save this plate?", tableName: "Plate", comment: "Plate: closing with unsaved changes, title"),
                   isPresented: $isPresented) {
                Button(action: save) {
                    Text("Save Plate", tableName: "Plate", comment: "Plate: keeps the plate to continue later")
                }
                .keyboardShortcut(.defaultAction)
                Button(role: .destructive, action: discard) {
                    Text("Discard", tableName: "Plate", comment: "Plate: closes without keeping the plate")
                }
                Button(role: .cancel) {}
            } message: {
                objectCount == 1
                    ? Text("It has 1 object that isn't saved. A saved plate waits under Continue in Library.", tableName: "Plate",
                           comment: "Plate: closing with unsaved changes, one object")
                    : Text("It has \(objectCount) objects that aren't saved. A saved plate waits under Continue in Library.", tableName: "Plate",
                           comment: "Plate: closing with unsaved changes, several objects")
            }
            .alert(LocalizedStringResource("This plate couldn't be saved", table: "Plate", comment: "Plate: saving on close failed, title"),
                   item: $error) { _ in
                Button(role: .destructive, action: discard) {
                    Text("Close Without Saving", tableName: "Plate", comment: "Plate: closes after saving failed")
                }
                Button(role: .cancel) {}
            } message: { error in
                Text(error)
            }
    }
}
