// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// All · Models · G-code · Scans as the kit's chips under the title (`scene.library`).
struct LibraryKindMenuView: View {
    @Binding var scope: LibraryScope

    var body: some View {
        HorizontalMenu(selection: $scope) {
            ForEach(LibraryScope.allCases) { kind in
                Label { Text(kind.libraryTitle) } icon: { Image(systemName: kind.systemImage) }
                    .tag(kind)
                    .accessibilityIdentifier("library.kind.\(kind.rawValue)")
            }
        }
    }
}

#if DEBUG
#Preview("Kinds · compact") {
    @Previewable @State var scope = LibraryScope.all
    LibraryKindMenuView(scope: $scope)
}

#Preview("Kinds · AX5") {
    @Previewable @State var scope = LibraryScope.prints
    LibraryKindMenuView(scope: $scope).dynamicTypeSize(.accessibility5)
}
#endif
