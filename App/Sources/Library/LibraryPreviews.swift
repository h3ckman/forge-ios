// SPDX-License-Identifier: AGPL-3.0-only
#if DEBUG
import ForgeUI
import ProjectFormat
import ProjectStore
import SwiftUI

// Library's rebuilt views at each layout class and an accessibility size, on a made-up folder
// tree (SWIFTUI-3): the root on the app's stores, a folder as icons, a list and columns, cards,
// rows, the menus and the select bar.

enum LibraryPreviewSample {
    static let root = URL(fileURLWithPath: "/Library Preview/3d Printing", isDirectory: true)

    static func file(_ path: String, _ kind: ProjectFile.Kind, folder: String = "", size: Int64 = 480_000) -> ProjectFile {
        ProjectFile(url: root.appendingPathComponent(path), kind: kind, folder: folder, size: size, modified: .now)
    }

    static func project(_ path: String, _ files: [ProjectFile]) -> Project {
        Project(url: root.appendingPathComponent(path), name: (path as NSString).lastPathComponent, files: files, isForgeProject: false)
    }

    static let tree: ProjectGroup = {
        let minis = ProjectGroup(url: root.appendingPathComponent("Minis"), name: "Minis", groups: [], projects: [
            project("Minis/Dragon", [file("Minis/Dragon/dragon.stl", .model), file("Minis/Dragon/v1/dragon.gcode", .gcode, folder: "v1")]),
            project("Minis/Knight", [file("Minis/Knight/knight.stl", .model)]),
        ], files: [])
        return ProjectGroup(url: root, name: "3d Printing", groups: [minis], projects: [
            project("Phone Stand", [file("Phone Stand/stand.stl", .model), file("Phone Stand/stand.gcode", .gcode)]),
        ], files: [file("benchy.gcode", .gcode, size: 2_400_000), file("mug.usdz", .model, size: 9_000_000)])
    }()
}

private struct LibraryPreview<Page: View>: View {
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
            .environment(\.workspaceLayout, layout)
            .environment(\.horizontalSizeClass, layout == .compact ? .compact : .regular)
            .environment(\.drawsLibraryThumbnails, false)
    }
}

private struct FolderPreview: View {
    let layout: LibraryLayout
    @State private var path = NavigationPath()
    @State private var info: LibraryItem?
    @Namespace private var zoom

    var body: some View {
        NavigationStack(path: $path) {
            LibraryBrowserView(library: LibraryPreviewSample.tree, key: "preview", title: Text(verbatim: "3d Printing"),
                               keptPlates: .shared, printers: .shared, path: $path, info: $info, zoom: zoom)
                .navigationBarTitleDisplayMode(.inline)
        }
        .onAppear { UserDefaults.standard.set(layout.rawValue, forKey: "library.layout") }
    }
}

#Preview("Library · compact") {
    LibraryPreview { LibraryView(keptPlates: .shared, discover: .shared, sites: .shared, printers: .shared, showingSettings: .constant(false)) }
}
#Preview("Library · expanded") {
    LibraryPreview(.expanded) { LibraryView(keptPlates: .shared, discover: .shared, sites: .shared, printers: .shared, showingSettings: .constant(false)) }
}
#Preview("Library · AX5") {
    LibraryPreview { LibraryView(keptPlates: .shared, discover: .shared, sites: .shared, printers: .shared, showingSettings: .constant(false)) }
        .dynamicTypeSize(.accessibility5)
}
#Preview("Folder icons · compact") { LibraryPreview { FolderPreview(layout: .grid) } }
#Preview("Folder icons · expanded") { LibraryPreview(.expanded) { FolderPreview(layout: .grid) } }
#Preview("Folder icons · AX5") { LibraryPreview { FolderPreview(layout: .grid) }.dynamicTypeSize(.accessibility5) }
#Preview("Folder list · compact") { LibraryPreview { FolderPreview(layout: .list) } }
#Preview("Folder list · AX5") { LibraryPreview { FolderPreview(layout: .list) }.dynamicTypeSize(.accessibility5) }
#Preview("Folder columns · expanded") { LibraryPreview(.expanded) { FolderPreview(layout: .columns) } }
#Preview("Card and row · compact") {
    LibraryPreview {
        List {
            LibraryCardView(item: .project(LibraryPreviewSample.tree.projects[0]), store: .shared, details: nil).frame(width: 180)
            LibraryCardView(item: .folder(LibraryPreviewSample.tree.groups[0]), store: .shared, details: nil).frame(width: 180)
            LibraryRowView(item: .file(LibraryPreviewSample.tree.files[0], in: nil), store: .shared, details: nil)
            LibraryItemPreviewView(item: .file(LibraryPreviewSample.tree.files[1], in: nil), store: .shared, details: nil)
        }
    }
}
#Preview("Card and row · AX5") {
    LibraryPreview {
        List {
            LibraryCardView(item: .project(LibraryPreviewSample.tree.projects[0]), store: .shared, details: nil)
            LibraryRowView(item: .file(LibraryPreviewSample.tree.files[0], in: nil), store: .shared, details: nil)
        }
    }
    .dynamicTypeSize(.accessibility5)
}
#Preview("Menus · compact") {
    LibraryPreview {
        List {
            Section { LibrarySaveLocationMenuView(store: .shared, saveFolderID: .constant(nil)) {} }
            Section {
                LibraryItemMenuView(actions: LibraryItemActions(item: .project(LibraryPreviewSample.tree.projects[0]), details: nil),
                                    store: .shared) { _ in }
            }
            Section {
                LibrarySelectionActionsView(selected: [.file(LibraryPreviewSample.tree.files[0], in: nil)], store: .shared) { _ in }
            }
            Section { LibraryReadingStatusView(store: .shared) }
        }
    }
}
#endif
