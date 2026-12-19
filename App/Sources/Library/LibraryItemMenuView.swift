// SPDX-License-Identifier: AGPL-3.0-only
import ProjectFormat
import SwiftUI

/// An item's context menu, as Files draws one: View in 3D · Print… · Share as a row of three
/// across, then Get Info, Show in Files and Show Project. Nothing renames, moves or deletes
/// (forge D-12).
struct LibraryItemMenuView: View {
    let actions: LibraryItemActions
    let store: ProjectsStore
    let perform: (LibraryItemAction) -> Void

    var body: some View {
        if !actions.top.isEmpty {
            ControlGroup {
                ForEach(actions.top, id: \.self) { control($0) }
            }
        }
        Section {
            ForEach(actions.more, id: \.self) { button($0) }
        }
    }

    @ViewBuilder private func control(_ action: LibraryItemAction) -> some View {
        switch action {
        case .share(let files):
            ShareLink(items: LibraryFileTransfer.of(files, store: store)) { transfer in
                SharePreview(transfer.name, image: Image(systemName: transfer.systemImage))
            } label: {
                Label { Text(action.title) } icon: { Image(systemName: action.systemImage) }
            }
            .accessibilityIdentifier(action.accessibilityID)
        case .printOnPlate(let models) where models.count > 1:
            Menu {
                ForEach(models) { model in
                    Button(model.name, systemImage: "cube") { perform(.printOnPlate([model])) }
                }
            } label: {
                Label { Text(action.title) } icon: { Image(systemName: action.systemImage) }
            }
            .accessibilityIdentifier(action.accessibilityID)
        default:
            button(action)
        }
    }

    private func button(_ action: LibraryItemAction) -> some View {
        Button {
            perform(action)
        } label: {
            Label { Text(action.title) } icon: { Image(systemName: action.systemImage) }
        }
        .accessibilityIdentifier(action.accessibilityID)
    }
}
