// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Observation
import QuickLook
import SwiftUI
import ModelViewer
import ProjectFormat
import ProjectStore

/// Opens a Library file in its 3D view: models on the plate, G-code in the toolpath viewer,
/// USDZ captures in Quick Look. Reading a file that is only in iCloud downloads it first;
/// nothing is moved or changed (forge D-12).
@MainActor @Observable
final class LibraryOpener {
    /// The file being opened (downloading or reading), for a progress mark on its item.
    private(set) var opening: URL?
    var error: String?
    /// A copy of a USDZ capture for Quick Look, which reads outside the folder's security scope.
    var quickLook: URL?

    func open(_ file: ProjectFile, title: String? = nil, store: ProjectsStore, workspace: OpenWorkspaceAction,
              router: AppRouter = .shared) {
        guard opening == nil else { return }
        let location = store.location(of: file.url)
        if file.kind == .gcode {
            router.gcodeFile = OpenedGCode(url: file.url, location: location, name: store.leavingName(of: file.url))
            return
        }
        opening = file.url
        Task {
            defer { opening = nil }
            do {
                if file.isUSDZ {
                    quickLook = try await Self.copyForQuickLook(file.url, in: location)
                } else {
                    let name = title ?? file.url.deletingPathExtension().lastPathComponent
                    workspace.with(try await store.models(in: file), title: name,
                                   destination: SliceDestination(location: location, modelFile: file.url))
                }
            } catch {
                self.error = error.localizedDescription
            }
        }
    }

    private static func copyForQuickLook(_ file: URL, in location: ProjectLocation) async throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("QuickLook-\(UUID().uuidString)", isDirectory: true)
        let copy = folder.appendingPathComponent(file.lastPathComponent)
        try await FolderAccess.read(file, in: location) { url in
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try FileManager.default.copyItem(at: url, to: copy)
        }
        return copy
    }
}

extension View {
    /// What opening a file shows: Quick Look for a capture, and an alert when it can't open.
    func libraryOpening(_ opener: LibraryOpener) -> some View {
        @Bindable var opener = opener
        return self
            .quickLookPreview($opener.quickLook)
            .alert("Couldn't open the file", isPresented: Binding(get: { opener.error != nil }, set: { if !$0 { opener.error = nil } })) {
                Button("OK") { opener.error = nil }
            } message: {
                Text(opener.error ?? "")
            }
    }
}
