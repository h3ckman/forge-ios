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

    static let canvasBackground = Color(white: 0.12)

    /// SlicerKit's palette with every color from the design tokens, keyed by GCodeKit's
    /// feature names, on the canvas's dark background.
    static let palette: GCodePreview.Palette = {
        var palette = GCodePreview.Palette.standard
        palette.features = Dictionary(uniqueKeysWithValues: Tokens.GCode.Feature.byName.map {
            (GCodeDocument.Feature(rawValue: $0.key), Color($0.value))
        })
        palette.otherFeature = Color(Tokens.GCode.otherFeature)
        palette.travel = Color(Tokens.GCode.travel)
        palette.toolMarker = Color(Tokens.GCode.toolMarker)
        // The Workspace's canvas is always dark, like desktop slicers (docs/workspace.md).
        palette.background = PreviewPane.canvasBackground
        palette.bed = Color(white: 0.4)
        return palette
    }()
}
