// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import ProjectStore
import SwiftUI

/// A fresh install's Library: what Library is, the ways in stacked full width (UI-24), and where
/// new projects save, without asking.
struct LibraryEmptyView: View {
    /// "On My iPhone › Thingforge", where new projects save.
    let savePlace: String?
    let findModel: () -> Void
    let importModel: () -> Void
    let addFolder: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label("Everything You Make, in One Place", systemImage: "books.vertical")
        } description: {
            Text("Models you find or make, the G-code you slice and your scans gather here.")
        } actions: {
            VStack(spacing: Tokens.Spacing.s) {
                Button("Find a Model", action: findModel)
                    .actionButton(.primary, fillsWidth: true)
                    .accessibilityIdentifier("library.empty.find")
                Button("Import a Model", action: importModel)
                    .actionButton(.secondary, fillsWidth: true)
                    .accessibilityIdentifier("library.empty.import")
                Button("Use a Folder You Already Have", action: addFolder)
                    .actionButton(.secondary, fillsWidth: true)
                    .accessibilityIdentifier("library.empty.folder")
            }
        }
        .safeAreaInset(edge: .bottom) {
            if let savePlace {
                Label("New projects save to \(savePlace)", systemImage: "folder")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding()
            }
        }
    }
}

#if DEBUG
#Preview("Empty · compact") {
    LibraryEmptyView(savePlace: "On My iPhone › Thingforge", findModel: {}, importModel: {}, addFolder: {})
}

#Preview("Empty · expanded") {
    LibraryEmptyView(savePlace: "iCloud Drive › 3d Printing", findModel: {}, importModel: {}, addFolder: {})
        .environment(\.horizontalSizeClass, .regular)
}

#Preview("Empty · AX5") {
    LibraryEmptyView(savePlace: "On My iPhone › Thingforge", findModel: {}, importModel: {}, addFolder: {})
        .dynamicTypeSize(.accessibility5)
}
#endif
