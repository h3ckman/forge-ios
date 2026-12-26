// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import ProjectFormat
import ProjectStore
import SwiftUI

/// A project's page: the cover with View in 3D, its name, and Print… or a draft's Continue, then its G-code in words
/// with Print… each, its scans, its files, and Show in Files. Get Info sits in the bar. Reads
/// only; nothing here renames, moves or deletes (forge D-12).
struct LibraryProjectPageView: View {
    let project: Project
    let store: ProjectsStore
    let printers: PrinterLibrary
    @Binding var path: NavigationPath
    /// Get Info's item, shown in the stack's inspector.
    @Binding var info: LibraryItem?
    @State private var opener = LibraryOpener()
    /// Continue, for a saved draft. Pictures of the page start it with its dialog up.
    @State var draftOpener = LibraryDraftOpener()
    @State private var printing: ProjectFile?
    @State private var viewing: ProjectFile?
    @State private var printAfterViewing: ProjectFile?
    @State private var width: CGFloat = 0
    @Namespace private var zoom
    @Environment(LibraryDetails.self) private var details
    @Environment(AppRouter.self) private var router
    @Environment(\.openWorkspace) private var openWorkspace
    @Environment(\.openURL) private var openURL

    private var item: LibraryItem { .project(project) }
    private var projectDetails: ProjectDetails? { details.details[project.url] }

    /// G-code, newest first.
    private var gcode: [ProjectFile] {
        project.files.filter { $0.kind == .gcode }.sorted { ($0.modified ?? .distantPast) > ($1.modified ?? .distantPast) }
    }

    var body: some View {
        List {
            Section {
                LibraryProjectHeroView(item: item, store: store, details: projectDetails, draftOpener: draftOpener, opening: opener.opening, zoom: zoom) { perform($0) }
            }

            if !gcode.isEmpty {
                Section {
                    ForEach(gcode) { file in
                        LibraryGCodeRowView(file: file, record: projectDetails?.prints[file.url], store: store) { printing = file }
                    }
                } header: {
                    Text("G-code", tableName: "Library", comment: "Project page: the section of G-code files")
                }
            }

            if let scans = projectDetails?.captures, !scans.isEmpty {
                Section {
                    ForEach(scans) { LibraryScanRowView(scan: $0) }
                } header: {
                    Text("Scans", tableName: "Library", comment: "Project page: the section of scans")
                }
            }

            if !project.files.isEmpty {
                Section {
                    ForEach(project.files) { file in
                        let fileItem = LibraryItem.file(file, in: project)
                        LibraryFileRowView(item: fileItem, store: store, detail: fileLine(file), isOpening: opener.opening == file.url) {
                            perform($0, on: fileItem)
                        }
                    }
                } header: {
                    Text("Files", tableName: "Library", comment: "Project page: the section of every file in the project")
                }
            }

            if let url = FilesApp.url(showing: project.url) {
                Section {
                    Button {
                        openURL(url)
                    } label: {
                        Label { Text("Show in Files", tableName: "Library", comment: "Project page: opens the Files app at the project") } icon: {
                            Image(systemName: "arrow.up.forward.app")
                        }
                    }
                    .accessibilityIdentifier("library.project.show-in-files")
                }
            }
        }
        .listStyle(.insetGrouped)
        .contentMargins(.horizontal, readableMargin, for: .scrollContent)
        .onGeometryChange(for: CGFloat.self, of: \.size.width) { width = $0 }
        .refreshable {
            await store.refresh(force: true)
            await readDetails()
        }
        .navigationTitle(project.name)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    info = item
                } label: {
                    Label { Text("Get Info", tableName: "Library", comment: "Project page: shows the project's info") } icon: { Image(systemName: "info.circle") }
                }
                .accessibilityIdentifier("library.project.info")
            }
        }
        .task(id: project) { await readDetails() }
        .sheet(item: $printing) { file in
            LibraryPrintSheetView(file: file, name: store.leavingName(of: file.url), location: store.location(of: file.url), printers: printers)
        }
        .fullScreenCover(item: $viewing, onDismiss: printAfterLooking) { file in
            ModelViewerCoverView(file: file, projects: store, print: { printAfterViewing = file })
                .zoomTransition(from: file.url, in: zoom)
        }
        .libraryOpening(opener)
        .alert(LocalizedStringResource("Couldn’t Continue the Draft", table: "Library", comment: "Project page: Continue failed, title"),
               item: $draftOpener.error) { _ in
            Button {} label: { Text("OK", tableName: "Library", comment: "Library: closes the alert") }
        } message: { error in
            Text(verbatim: error)
        }
        .onDisappear { draftOpener.forget() }
        .accessibilityIdentifier("library.project")
    }

    /// Read afresh each time: a draft's capture can arrive from iCloud without the project's
    /// date changing, and Continue waits on it.
    private func readDetails() async {
        await details.load([project], afresh: true, location: store.location(of:))
    }

    /// Keeps the page to a readable width on a wide iPad window; nil keeps the inset list's own
    /// margins, which a zero margin would take away.
    private var readableMargin: CGFloat? { width > 760 ? (width - 760) / 2 : nil }

    /// "v2 · Model · 1.2 MB · In iCloud": where in the project, the kind, the size. G-code says
    /// which printer it was sliced for and when ("G-code · Bambu Lab A1 · Sliced 19 Dec ·
    /// 1.2 MB"), in place of the folder slicing named after the time; a scan's folder is named
    /// the same way, so it goes too.
    private func fileLine(_ file: ProjectFile) -> String {
        var parts: [String] = []
        let namedByTime = file.kind == .gcode || file.folder.hasPrefix(ProjectLayout.capturesFolder)
        if !file.folder.isEmpty, !namedByTime { parts.append(file.folder.replacingOccurrences(of: "/", with: " › ")) }
        parts.append(LibraryItem.file(file, in: project).kindWord)
        if file.kind == .gcode {
            let record = projectDetails?.prints[file.url]
            if let printer = record?.printer { parts.append(printer) }
            if let date = record?.created ?? file.modified {
                parts.append(String(localized: "Sliced \(date.formatted(.dateTime.day().month()))", table: "Library",
                                    comment: "Project page: when the G-code was sliced"))
            }
        }
        if let size = file.size { parts.append(size.formatted(.byteCount(style: .file))) }
        if file.isInCloudOnly { parts.append(String(localized: "In iCloud", table: "Library", comment: "Project page: the file isn't downloaded")) }
        return parts.joined(separator: " · ")
    }

    private func perform(_ action: LibraryItemAction, on target: LibraryItem? = nil) {
        switch action {
        case .page(let page):
            path.append(page)
        case .modelPage(let file):
            path.append(ModelPageRoute.file(file))
        case .viewIn3D(let file):
            if file.opensOnPlate {
                viewing = file
            } else {
                opener.open(file, title: project.name, store: store, workspace: openWorkspace, router: router)
            }
        case .printOnPlate(let models):
            if let model = models.first {
                opener.open(model, title: project.name, store: store, workspace: openWorkspace, router: router)
            }
        case .printSheet(let file):
            printing = file
        case .share:
            break
        case .getInfo:
            info = target ?? item
        case .showInFiles(let url):
            if let files = FilesApp.url(showing: url) { openURL(files) }
        case .showProject(let url):
            path.append(LibraryPage.project(url))
        }
    }

    /// Print… from the 3D cover, once it has closed.
    private func printAfterLooking() {
        guard let file = printAfterViewing else { return }
        printAfterViewing = nil
        opener.open(file, title: project.name, store: store, workspace: openWorkspace, router: router)
    }
}
