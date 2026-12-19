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
    /// The scrubber's layer and move, counted from 1, kept in step with the preview's indices.
    @State private var shownLayer = 1
    @State private var shownMove = 1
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
                LayerScrubber(layer: $shownMove, layers: moves.count) { index in
                    Text("Move \(index) of \(moves.count)", tableName: "Plate", comment: "G-code: the scrubbed move, then the layer's moves")
                }
                .id(top)
            } else {
                LayerScrubber(layer: $shownLayer, layers: document.layers.count, marks: marks) { layer in
                    Self.describe(layer: layer, in: document, units: units)
                }
            }
        }
        .accessibilityIdentifier("gcode.scrubber")
        .onChange(of: layerAlone) { _, alone in layers = (alone ? top : 0)...top }
        .onChange(of: layers, initial: true) { syncFromPreview() }
        .onChange(of: move, initial: true) { syncFromPreview() }
        .onChange(of: shownLayer) { _, layer in showLayer(layer) }
        .onChange(of: shownMove) { _, index in showMove(index) }
        .onChange(of: showsMoves) { _, _ in move = nil }
        .task(id: document.layers.count) { marks = await Self.toolChanges(in: document) }
    }

    private var topMoves: (lowerBound: Int, count: Int)? {
        guard document.layers.indices.contains(top) else { return nil }
        let range = document.layers[top].moveRange
        return (range.lowerBound, range.count)
    }

    /// The scrubber's numbers from the preview's: the top layer, and the move in it (the last
    /// when the whole layer shows).
    private func syncFromPreview() {
        if shownLayer != top + 1 { shownLayer = top + 1 }
        let index = topMoves.map { moves in move.map { $0 - moves.lowerBound + 1 } ?? moves.count } ?? 1
        if shownMove != index { shownMove = index }
    }

    /// A scrubbed layer, counted from 1, as the preview's layers; the whole layer shows.
    private func showLayer(_ layer: Int) {
        let index = min(max(layer - 1, 0), max(document.layers.count - 1, 0))
        guard index != top || layers.lowerBound != (layerAlone ? index : 0) else { return }
        layers = (layerAlone ? index : 0)...index
        move = nil
    }

    /// A scrubbed move in the top layer, counted from 1; the last draws the whole layer.
    private func showMove(_ index: Int) {
        guard let moves = topMoves else { return }
        let wanted = index >= moves.count ? nil : moves.lowerBound + max(index, 1) - 1
        if move != wanted { move = wanted }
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
