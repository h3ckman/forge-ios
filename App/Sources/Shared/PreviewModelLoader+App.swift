// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import ModelViewer

extension PreviewModelLoader {
    /// A model read for one of the app's own pictures (Library's drawn picture, the model page's):
    /// reduced to `targetTriangles` as the Quick Look extensions read it, but with no file-size
    /// gate for files read whole (ASCII STL, 3MF, OBJ). The app has far more memory than an
    /// extension and opens the same files whole on the plate with no gate, and Phase 3 ruling 11
    /// sets no app-wide limit. Sampo3D's own triangle limit still holds for files read whole.
    nonisolated static func loadInApp(contentsOf url: URL, targetTriangles: Int) throws -> PreviewModel {
        try load(contentsOf: url, targetTriangles: targetTriangles, maxWholeFileBytes: .max)
    }
}
