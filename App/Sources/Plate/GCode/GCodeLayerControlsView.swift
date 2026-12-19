// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import GCodeKit
import SwiftUI

/// The G-code's scrubber, shared by the plate's Preview and the G-code viewer: the kit's
/// `LayerScrubber` over the layers ("Layer 128 · 25.6 mm"), ticked where the tool changes, and a
/// Moves toggle that turns the same scrubber onto the top layer's moves ("Move 412 of 900").
/// It drives `GCodePreview` through its bindings, with the preview's own controls hidden.
struct GCodeLayerControlsView: View {
    let document: GCodeDocument
    /// The shown layers, as indices into `document.layers`; the top one is the scrubbed one.
    @Binding var layers: ClosedRange<Int>
    /// The last move drawn, an index into `document.moves`; nil draws the whole top layer.
    @Binding var move: Int?
    @Binding var showsMoves: Bool
    /// Only the top layer, not the layers under it.
    var layerAlone = false
    @State private var marks: [Int] = []
    @Environment(\.displayUnits) private var units

    private var top: Int { min(layers.upperBound, max(document.layers.count - 1, 0)) }

    var body: some View {
        HStack(spacing: Tokens.Spacing.s) {
            Toggle(isOn: $showsMoves) {
                Label { Text("Moves", tableName: "Plate", comment: "G-code: scrubs the top layer's moves instead of the layers") }
                    icon: { Image(systemName: "point.topleft.down.to.point.bottomright.curvepath") }
            }
            .toggleStyle(.button)
            .labelStyle(.iconOnly)
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .controlSize(.large)
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .accessibilityShowsLargeContentViewer()
            .accessibilityIdentifier("gcode.moves")
            if showsMoves, let moves = topMoves, moves.count > 0 {
                LayerScrubber(layer: moveBinding(moves), layers: moves.count) { index in
                    Text("Move \(index) of \(moves.count)", tableName: "Plate", comment: "G-code: the scrubbed move, then the layer's moves")
                }
                .id(top)
            } else {
                LayerScrubber(layer: layerBinding, layers: document.layers.count, marks: marks) { layer in
                    Self.describe(layer: layer, in: document, units: units)
                }
            }
        }
        .accessibilityIdentifier("gcode.scrubber")
        .onChange(of: layerAlone) { _, alone in layers = (alone ? top : 0)...top }
        .onChange(of: showsMoves) { _, _ in move = nil }
        .task(id: document.layers.count) { marks = await Self.toolChanges(in: document) }
    }

    private var topMoves: (lowerBound: Int, count: Int)? {
        guard document.layers.indices.contains(top) else { return nil }
        let range = document.layers[top].moveRange
        return (range.lowerBound, range.count)
    }

    /// The scrubber's layer, counted from 1, as the preview's index.
    private var layerBinding: Binding<Int> {
        Binding(get: { top + 1 }, set: { layer in
            let index = min(max(layer - 1, 0), max(document.layers.count - 1, 0))
            layers = (layerAlone ? index : 0)...index
            move = nil
        })
    }

    /// The scrubber's move in the top layer, counted from 1; the last one draws the whole layer.
    private func moveBinding(_ moves: (lowerBound: Int, count: Int)) -> Binding<Int> {
        Binding(get: { move.map { $0 - moves.lowerBound + 1 } ?? moves.count }, set: { index in
            move = index >= moves.count ? nil : moves.lowerBound + max(index, 1) - 1
        })
    }

    /// "Layer 128 · 25.6 mm": the layer, counted from 1, and its height in the person's unit.
    static func describe(layer: Int, in document: GCodeDocument, units: DisplayUnits) -> Text {
        guard document.layers.indices.contains(layer - 1) else {
            return Text("Layer \(layer)", tableName: "Plate", comment: "G-code: a layer, counted from 1")
        }
        return Text("Layer \(layer) · \(units.length(document.layers[layer - 1].z))", tableName: "Plate",
                    comment: "G-code: a layer, counted from 1, then its height")
    }

    /// The layers, counted from 1, where the tool changes: a new filament or a color change.
    static func toolChanges(in document: GCodeDocument) async -> [Int] {
        await Task.detached(priority: .utility) {
            // A layer that ends on another tool than the one before: a layer's first moves can
            // still be the old tool's (the lift to the new height comes before the change).
            var marks: [Int] = []
            var tool = document.layers.first?.moves.last?.tool
            for (index, layer) in document.layers.enumerated().dropFirst() {
                guard let last = layer.moves.last else { continue }
                if let tool, last.tool != tool { marks.append(index + 1) }
                tool = last.tool
            }
            return marks
        }.value
    }
}
