// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ModelViewer

/// What "View in AR" shows: the selected object as placed on the plate (rotation and scale
/// applied), or the whole plate, reduced to a triangle count that stays smooth in AR.
struct ARContent {
    let name: String
    let mesh: TriangleMesh

    static let maxTriangles = 300_000
    /// Where the file handed to AR Quick Look is written; emptied before each one.
    static let folder = URL.temporaryDirectory.appending(path: "AR", directoryHint: .isDirectory)

    @MainActor init?(editor: PlateEditor, plateName: String) {
        let objects = editor.selectedObject.map { [$0] } ?? editor.plate.objects
        guard !objects.isEmpty else { return nil }
        let placed = objects.map { $0.mesh.transformed(by: $0.transform.matrix) }
        let merged = placed.count == 1 ? placed[0] : TriangleMesh.merged(placed)
        mesh = PreviewMesh.reduce(merged, maxTriangles: Self.maxTriangles)
        name = objects.count == 1 ? objects[0].name : plateName
    }
}

extension WorkspaceModel {
    /// Writes the model as a life-size USDZ and opens it in AR Quick Look (`arFile`).
    func showAR() {
        guard !isPreparingAR, let content = ARContent(editor: editor, plateName: title) else { return }
        isPreparingAR = true
        let (mesh, name, folder) = (content.mesh, content.name, ARContent.folder)
        Task {
            defer { isPreparingAR = false }
            do {
                arFile = try await Task.detached(priority: .userInitiated) {
                    try? FileManager.default.removeItem(at: folder)
                    return try ARModelFile.write(mesh, name: name, in: folder)
                }.value
            } catch {
                arError = error.localizedDescription
            }
        }
    }
}
