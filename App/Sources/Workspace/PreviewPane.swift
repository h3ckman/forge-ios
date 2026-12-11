// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import ForgeUI
import GCodeKit
import GCodeKitUI

/// Preview mode's canvas: the slice's G-code in SlicerKit's `GCodePreview`, with its layer
/// and move sliders, colored with Forge's G-code tokens (forge docs/ui-design.md, "Preview").
struct PreviewPane: View {
    let model: WorkspaceModel
    /// Snapshot tests draw a placeholder instead of Metal.
    var drawsCanvas = true

    var body: some View {
        ZStack {
            Self.canvasBackground.ignoresSafeArea()
            switch model.preview {
            case .loaded(let document):
                if drawsCanvas {
                    GCodePreview(document: document)
                        .gcodePreviewPalette(Self.palette)
                        .accessibilityLabel("G-code preview")
                } else {
                    CanvasPlaceholder()
                }
            case .failed(let message):
                ContentUnavailableView("Can't show this G-code", systemImage: "exclamationmark.triangle",
                                       description: Text(message))
            case .loading, .none:
                ProgressView("Reading the G-code…").tint(.white).foregroundStyle(.white)
            }
        }
        .task(id: model.result?.gcode) { await model.loadPreview() }
    }

    static let canvasBackground = ForgeGCodePalette.canvasBackground
    static let palette = ForgeGCodePalette.dark
}
