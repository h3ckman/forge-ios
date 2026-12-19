// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// Sort & View (`arrow.up.arrow.down`), as Books' library and Files' more menu have it: Show As
/// Icons, List or Columns as a row of three, as the kit's View menu shows its layouts; Sort By
/// as a submenu showing the current field, each option with its order as a subtitle; Folders First;
/// Show Everything Inside; Group by Project while everything inside shows. No Order item:
/// each field sorts one way.
///
/// App-side until ForgeUI has it (kit gap): `CollectionViewMenu` offers neither a third layout
/// nor toggles.
struct LibraryViewOptionsMenuView: View {
    @Binding var layout: LibraryLayout
    @Binding var sort: LibrarySort
    @Binding var foldersFirst: Bool
    @Binding var groupsByProject: Bool
    /// Show Everything Inside for this folder; nil on a kind's page, which always shows everything.
    var showsEverything: Binding<Bool>?
    var isFlat: Bool
    var offersColumns: Bool

    var body: some View {
        Menu {
            Picker(selection: $layout) {
                ForEach(LibraryLayout.allCases.filter { offersColumns || $0 != .columns }) { option in
                    Label { Text(option.title) } icon: { Image(systemName: option.systemImage) }
                        .tag(option)
                }
            } label: {
                Text("Show As")
            }
            .pickerStyle(.palette)
            Picker(selection: $sort) {
                ForEach(LibrarySort.allCases) { option in
                    Label {
                        Text(option.title)
                        Text(option.order)
                    } icon: {
                        Image(systemName: option.systemImage)
                    }
                    .tag(option)
                }
            } label: {
                Label("Sort By", systemImage: "arrow.up.arrow.down")
            }
            .pickerStyle(.menu)
            Section {
                if !isFlat { Toggle("Folders First", systemImage: "folder", isOn: $foldersFirst) }
                if let showsEverything {
                    Toggle("Show Everything Inside", systemImage: "square.grid.3x3", isOn: showsEverything)
                }
                if isFlat { Toggle("Group by Project", systemImage: "square.stack", isOn: $groupsByProject) }
            }
        } label: {
            Label("Sort & View", systemImage: "arrow.up.arrow.down")
        }
        .accessibilityIdentifier("library.view-options")
    }
}

#if DEBUG
#Preview("Sort & View · compact") {
    @Previewable @State var layout = LibraryLayout.grid
    @Previewable @State var sort = LibrarySort.name
    @Previewable @State var foldersFirst = true
    @Previewable @State var groups = true
    @Previewable @State var everything = false
    NavigationStack {
        Text(verbatim: "Library")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    LibraryViewOptionsMenuView(layout: $layout, sort: $sort, foldersFirst: $foldersFirst, groupsByProject: $groups,
                                               showsEverything: $everything, isFlat: false, offersColumns: true)
                }
            }
    }
}

#Preview("Sort & View · AX5") {
    @Previewable @State var layout = LibraryLayout.list
    @Previewable @State var sort = LibrarySort.size
    @Previewable @State var foldersFirst = true
    @Previewable @State var groups = true
    NavigationStack {
        Text(verbatim: "Library")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    LibraryViewOptionsMenuView(layout: $layout, sort: $sort, foldersFirst: $foldersFirst, groupsByProject: $groups,
                                               showsEverything: nil, isFlat: true, offersColumns: false)
                }
            }
    }
    .dynamicTypeSize(.accessibility5)
}
#endif
