// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

extension View {
    /// The alert that says why a draft couldn't be saved or made: Create's home and typing page,
    /// the camera and Build Model show the same one. When the draft's own project changed or is
    /// gone, it offers `saveAsNewProject`.
    func saveProblemAlert(_ title: LocalizedStringResource, problem: Binding<SaveProblem?>,
                          saveAsNewProject: @escaping () -> Void) -> some View {
        alert(title, item: problem) { problem in
            if problem.offersNewProject {
                Button(action: saveAsNewProject) {
                    Text("Save as New Project", tableName: "Create", comment: "Create: a continued draft's own project changed or is gone, so it's saved as another")
                }
                Button(role: .cancel) {} label: { Text("Cancel", tableName: "Create", comment: "Create: closes the alert, keeping the draft") }
            } else {
                Button {} label: { Text("OK", tableName: "Create", comment: "Create: closes the alert") }
            }
        } message: { problem in
            Text(verbatim: problem.message)
        }
    }
}
