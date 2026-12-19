// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import ModelViewer
import SwiftUI

/// The selected object's tools, docked at the canvas's edge: Move, Rotate and Scale in the kit's
/// palette (its grabber moves it to the other side), then Lay on Face and Snapping as glass
/// toggles in the same container. While Lay on Face picks a face, its bar takes their place.
struct PlateToolPaletteView: View {
    @Bindable var editor: PlateEditor
    @Binding var dock: HorizontalEdge

    var body: some View {
        if editor.isPickingFace {
            layFlatBar
        } else {
            // The palette's own glass, then the toggles' apart from it, so they read as two groups.
            GlassEffectContainer(spacing: Tokens.Spacing.xs) {
                VStack(spacing: Tokens.Spacing.l) {
                    GlassToolPalette(selection: $editor.mode, dock: $dock) {
                        ForEach(GizmoMode.allCases) { mode in
                            Self.label(for: mode).tag(mode).help(Self.help(for: mode))
                        }
                    }
                    VStack(spacing: Tokens.Spacing.xs) {
                        Button {
                            editor.isPickingFace = true
                        } label: {
                            Label { Text("Lay on Face", tableName: "Plate", comment: "Plate: tap a face to put it on the bed") }
                                icon: { Image(systemName: "square.on.square.squareshape.controlhandles") }
                        }
                        .help(Text("Lay on Face (F)", tableName: "Plate", comment: "Plate: Lay on Face's pointer help"))
                        .accessibilityIdentifier("plate.lay-on-face")
                        Toggle(isOn: $editor.snapping.isEnabled) {
                            Label { Text("Snapping", tableName: "Plate", comment: "Plate: snaps moves to 1 mm, turns to 15° and sizes to 5%") }
                                icon: { Image(systemName: "dot.squareshape.split.2x2") }
                        }
                        .toggleStyle(.button)
                        .help(Text("Snapping: 1 mm, 15°, 5%", tableName: "Plate", comment: "Plate: Snapping's pointer help"))
                        .accessibilityIdentifier("plate.snapping")
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .controlSize(.large)
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .accessibilityShowsLargeContentViewer()
        }
    }

    /// Today's Lay on Face bar: what to tap, Automatic until a face is picked, then Lay Flat, and X.
    private var layFlatBar: some View {
        HStack(spacing: Tokens.Spacing.s) {
            Group {
                if editor.layFlatPreview == nil {
                    Text("Tap a face to put it on the bed", tableName: "Plate", comment: "Plate: Lay on Face, before a face is picked")
                } else {
                    Text("Tap it again, or Lay Flat", tableName: "Plate", comment: "Plate: Lay on Face, once a face is picked")
                }
            }
            .font(.footnote)
            .padding(.leading, Tokens.Spacing.m)
            if editor.layFlatPreview != nil {
                Button { editor.applyLayFlatPreview() } label: {
                    Text("Lay Flat", tableName: "Plate", comment: "Plate: lays the object on the picked face")
                }
                .buttonStyle(.glassProminent)
            } else if let id = editor.selection {
                Button {
                    editor.autoLayFlat(id)
                    editor.isPickingFace = false
                } label: {
                    Text("Automatic", tableName: "Plate", comment: "Plate: lays the object on its flattest face")
                }
                .buttonStyle(.glass)
            }
            Button(role: .close) { editor.isPickingFace = false }
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
        }
        .padding(Tokens.Spacing.xs)
        .glassEffect(.regular, in: .capsule)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("plate.lay-on-face-bar")
    }

    static func label(for mode: GizmoMode) -> Label<Text, Image> {
        switch mode {
        case .move: Label { Text("Move", tableName: "Plate", comment: "Plate: the move tool") } icon: { Image(systemName: "arrow.up.and.down.and.arrow.left.and.right") }
        case .rotate: Label { Text("Rotate", tableName: "Plate", comment: "Plate: the rotate tool") } icon: { Image(systemName: "rotate.3d") }
        case .scale: Label { Text("Scale", tableName: "Plate", comment: "Plate: the scale tool") } icon: { Image(systemName: "arrow.up.left.and.arrow.down.right") }
        }
    }

    static func help(for mode: GizmoMode) -> Text {
        switch mode {
        case .move: Text("Move (M)", tableName: "Plate", comment: "Plate: the move tool's pointer help")
        case .rotate: Text("Rotate (R)", tableName: "Plate", comment: "Plate: the rotate tool's pointer help")
        case .scale: Text("Scale (S)", tableName: "Plate", comment: "Plate: the scale tool's pointer help")
        }
    }
}
