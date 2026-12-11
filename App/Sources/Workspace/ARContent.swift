// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ModelViewer

/// What "View in AR" shows: the selected object as placed on the plate (rotation and scale
/// applied), or the whole plate, reduced to a triangle count that stays smooth in AR.
struct ARContent: Identifiable {
    let id = UUID()
    let name: String
    let mesh: TriangleMesh

    static let maxTriangles = 300_000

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
    func showAR() {
        arContent = ARContent(editor: editor, plateName: title)
    }
}
