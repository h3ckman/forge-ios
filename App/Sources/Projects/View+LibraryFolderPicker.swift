// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import ProjectStore

extension View {
    /// The system folder picker for adding a folder to the Library, opening in the save
    /// location rather than Recents (where a folder can't be picked).
    func libraryFolderPicker(isPresented: Binding<Bool>, store: ProjectsStore = .shared,
                             onPick: @escaping @MainActor (URL) async -> Void) -> some View {
        fileImporter(isPresented: isPresented, allowedContentTypes: [.folder]) { result in
            guard case .success(let url) = result else { return }
            Task { await onPick(url) }
        }
        .fileDialogDefaultDirectory(store.saveLocation.url)
    }
}
