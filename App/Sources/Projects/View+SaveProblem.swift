// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

extension View {
    /// The alert that says why a draft couldn't be saved or made: Create's home and typing page,
    /// the camera and Build Model show the same one.
    func saveProblemAlert(_ title: LocalizedStringResource, problem: Binding<SaveProblem?>) -> some View {
        alert(title, item: problem) { _ in
            Button {} label: { Text("OK", tableName: "Create", comment: "Create: closes the alert") }
        } message: { problem in
            Text(verbatim: problem.message)
        }
    }
}
