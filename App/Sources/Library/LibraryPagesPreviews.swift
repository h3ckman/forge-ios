// SPDX-License-Identifier: AGPL-3.0-only
#if DEBUG
import ForgeUI
import PrinterKit
import ProjectFormat
import ProjectStore
import SwiftUI

// Library's pages (L2) at each layout class and an accessibility size, on the made-up folder
// tree (SWIFTUI-3): a project's page, Get Info, the print sheet, Continue and Plates in
// Progress, the first-save note, Save To and the sidebar's rows.

private struct PagePreview<Page: View>: View {
    let layout: WorkspaceLayout
    @ViewBuilder var page: Page

    init(_ layout: WorkspaceLayout = .compact, @ViewBuilder page: () -> Page) {
        self.layout = layout
        self.page = page()
    }

    var body: some View {
        page
            .environment(AppRouter.shared)
            .environment(ProjectsStore.shared)
            .environment(LibraryDetails.shared)
            .environment(CreateFlow())
            .environment(\.workspaceLayout, layout)
            .environment(\.horizontalSizeClass, layout == .compact ? .compact : .regular)
            .environment(\.drawsLibraryThumbnails, false)
    }
}

private struct ProjectPagePreview: View {
    @State private var path = NavigationPath()
    @State private var info: LibraryItem?

    var body: some View {
        NavigationStack(path: $path) {
            LibraryProjectPageView(project: LibraryPreviewSample.tree.projects[0], store: .shared, printers: .shared, path: $path, info: $info)
                .navigationBarTitleDisplayMode(.inline)
        }
    }
}

#Preview("Project page · compact") { PagePreview { ProjectPagePreview() } }
#Preview("Project page · expanded") { PagePreview(.expanded) { ProjectPagePreview() } }
#Preview("Project page · AX5") { PagePreview { ProjectPagePreview() }.dynamicTypeSize(.accessibility5) }

#Preview("Get Info · project") {
    PagePreview {
        LibraryInfoPageView(item: .project(LibraryPreviewSample.tree.projects[0]), store: .shared, printers: .shared) {}
    }
}
#Preview("Get Info · G-code") {
    PagePreview {
        LibraryInfoPageView(item: .file(LibraryPreviewSample.tree.files[0], in: nil), store: .shared, printers: .shared) {}
    }
}
#Preview("Get Info · folder · AX5") {
    PagePreview {
        LibraryInfoPageView(item: .folder(LibraryPreviewSample.tree.groups[0]), store: .shared, printers: .shared) {}
    }
    .dynamicTypeSize(.accessibility5)
}

/// The Ender's name and look on demo mode's simulated printer, connected, as
/// `OverhaulLibrarySnapshotTests.printSheet()` has it: the preview never reaches a printer on
/// the network.
private enum PrintSheetPreviewPrinter {
    static var ender: PrinterRecord {
        var ender = PrinterRecord.previewEnder
        ender.connection = .init(connector: .demo, address: "")
        return ender
    }

    @MainActor static func store(for record: PrinterRecord) -> PrinterStore {
        let store = PrinterStore()
        store.connect(to: record)
        return store
    }
}

#Preview("Print sheet") {
    @Previewable @State var printers = PrinterLibrary(records: [PrintSheetPreviewPrinter.ender])
    @Previewable @State var store = PrintSheetPreviewPrinter.store(for: PrintSheetPreviewPrinter.ender)
    PagePreview {
        Color.clear.sheet(isPresented: .constant(true)) {
            LibraryPrintSheetView(file: LibraryPreviewSample.tree.files[0], name: LibraryPreviewSample.tree.files[0].name, location: ProjectsStore.shared.saveLocation,
                                  printers: printers, store: store)
        }
    }
}

#Preview("Continue · compact") {
    @Previewable @State var plates = KeptPlates.preview()
    PagePreview { ScrollView { LibraryContinueCardView(store: plates).padding() } }
}
#Preview("Continue · AX5") {
    @Previewable @State var plates = KeptPlates.preview()
    PagePreview { ScrollView { LibraryContinueCardView(store: plates).padding() } }
        .dynamicTypeSize(.accessibility5)
}
#Preview("Plates in Progress") {
    @Previewable @State var plates = KeptPlates.preview()
    PagePreview { LibraryPlatesInProgressView(store: plates) }
}

#Preview("First-save note") {
    PagePreview {
        Color.clear.sheet(isPresented: .constant(true)) {
            FirstSaveNoteSheetView(store: .shared).presentationDetents([.medium])
        }
    }
}
#Preview("Save To and the sidebar") {
    PagePreview {
        Form {
            SaveLocationPickerView(store: .shared)
            Section {
                SidebarLibraryKindLabelView(scope: .models)
                SidebarLibraryKindLabelView(scope: .prints)
                SidebarLibraryKindLabelView(scope: .captures)
                SidebarLocationRowView(folder: SidebarFolder(id: SidebarFolder.appFolderID, name: "Thingforge", isSaveLocation: true))
            }
        }
    }
}
#endif
