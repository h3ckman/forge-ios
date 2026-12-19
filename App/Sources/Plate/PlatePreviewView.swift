// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import GCodeKit
import GCodeKitUI
import SwiftUI

/// Preview, on the plate's cover: the slice's G-code in SlicerKit's preview with its own controls
/// hidden, driven by the shared scrubber over the bottom bar.
struct PlatePreviewView: View {
    let model: WorkspaceModel
    /// Previews and snapshot tests draw a placeholder instead of Metal.
    var drawsCanvas = true
    @State private var layers = 0...0
    @State private var move: Int?
    @State private var showsMoves = false
    /// The layer count `layers` was set for: the preview starts once it shows them all.
    @State private var layersSetFor: Int?

    var body: some View {
        ZStack {
            ForgeGCodePalette.canvasBackground.ignoresSafeArea()
            switch model.preview {
            case .loaded(let document):
                Group {
                    if layersSetFor != document.layers.count {
                        ProgressView()
                    } else if drawsCanvas {
                        GCodePreview(document: document, layers: $layers, move: $move)
                            .gcodePreviewControls(.hidden)
                            .gcodePreviewPalette(ForgeGCodePalette.dark)
                    } else {
                        CanvasPlaceholder()
                    }
                }
                .ignoresSafeArea(edges: .bottom)
                .safeAreaInset(edge: .bottom) {
                    if !document.layers.isEmpty {
                        GCodeLayerControlsView(document: document, layers: $layers, move: $move, showsMoves: $showsMoves)
                            .padding(.horizontal, Tokens.Spacing.l)
                            .padding(.bottom, Tokens.Spacing.s)
                    }
                }
                .task(id: document.layers.count) {
                    layers = 0...max(document.layers.count - 1, 0)
                    layersSetFor = document.layers.count
                }
                .accessibilityIdentifier("plate.preview")
            case .failed(let message):
                ContentUnavailableView {
                    Label {
                        Text("Can't Show This G-code", tableName: "Plate", comment: "Plate: Preview couldn't read the slice")
                    } icon: {
                        Image(systemName: "exclamationmark.triangle")
                    }
                } description: {
                    Text(message)
                }
            case .loading, .none:
                ProgressView {
                    Text("Reading the G-code…", tableName: "Plate", comment: "Plate: while Preview reads the slice")
                }
            }
        }
        .environment(\.colorScheme, .dark)
        .task(id: model.result?.gcode) { await model.loadPreview() }
    }
}
