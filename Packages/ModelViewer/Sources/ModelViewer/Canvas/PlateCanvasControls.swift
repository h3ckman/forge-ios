// SPDX-License-Identifier: AGPL-3.0-only
#if os(iOS)
import SwiftUI

/// The controls that float over the canvas (the only custom chrome, forge docs/ui-design.md):
/// the gizmo mode, lay flat, snapping, and reset view. Shown when an object is selected,
/// except Reset view, which is always there.
public struct PlateCanvasControls: View {
    @Bindable var editor: PlateEditor
    var onResetView: () -> Void

    public init(editor: PlateEditor, onResetView: @escaping () -> Void) {
        self.editor = editor
        self.onResetView = onResetView
    }

    public var body: some View {
        VStack(spacing: 10) {
            if editor.isPickingFace {
                layFlatBar
            } else if editor.selection != nil {
                toolBar
            }
            if editor.fitProblem != nil {
                Label { Text("Outside the build volume", bundle: .module) } icon: { Image(systemName: "exclamationmark.triangle.fill") }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(.red.opacity(0.85), in: .capsule)
            }
        }
        .animation(.snappy, value: editor.isPickingFace)
        .animation(.snappy, value: editor.selection)
        // A bar of fixed 44-point targets across the canvas: glyphs stop growing at large text
        // sizes, and a long press shows the large content viewer instead (as a tab bar does).
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    private var toolBar: some View {
        GlassEffectContainer {
            HStack(spacing: 4) {
                ForEach(GizmoMode.allCases) { mode in
                    Button { editor.mode = mode } label: {
                        Image(systemName: mode.systemImage)
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.plain)
                    .accessibilityShowsLargeContentViewer()
                    .foregroundStyle(editor.mode == mode ? Color.accentColor : .primary)
                    .accessibilityLabel(mode.label)
                    .accessibilityAddTraits(editor.mode == mode ? .isSelected : [])
                    .help(mode.label)
                }
                Divider().frame(height: 28)
                Button { editor.isPickingFace = true } label: {
                    Image(systemName: "square.on.square.squareshape.controlhandles").frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .accessibilityShowsLargeContentViewer()
                .accessibilityLabel(Text("Lay on face", bundle: .module))
                .help(Text("Lay on face (F)", bundle: .module))
                Button { editor.snapping.isEnabled.toggle() } label: {
                    Image(systemName: editor.snapping.isEnabled ? "dot.squareshape.split.2x2" : "squareshape.split.2x2.dotted")
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .accessibilityShowsLargeContentViewer()
                .foregroundStyle(editor.snapping.isEnabled ? Color.accentColor : .secondary)
                .accessibilityLabel(Text("Snapping", bundle: .module))
                .accessibilityValue(editor.snapping.isEnabled ? Text("On", bundle: .module) : Text("Off", bundle: .module))
                .help(Text("Snapping: 1 mm, 15°, 5 %", bundle: .module))
            }
            .padding(.horizontal, 6)
            .glassEffect(.regular.interactive(), in: .capsule)
        }
    }

    private var layFlatBar: some View {
        HStack(spacing: 8) {
            Text(editor.layFlatPreview == nil ? "Tap a face to put it on the bed" : "Tap it again, or Lay Flat",
                 bundle: .module)
                .font(.footnote)
                .padding(.leading, 12)
            if editor.layFlatPreview != nil {
                Button { editor.applyLayFlatPreview() } label: { Text("Lay Flat", bundle: .module) }
                    .buttonStyle(.borderedProminent)
            } else if let id = editor.selection {
                Button { editor.autoLayFlat(id); editor.isPickingFace = false } label: { Text("Automatic", bundle: .module) }
                    .buttonStyle(.bordered)
            }
            Button { editor.isPickingFace = false } label: {
                Image(systemName: "xmark").frame(width: 32, height: 32)
            }
            .buttonStyle(.plain)
            .accessibilityShowsLargeContentViewer()
            .accessibilityLabel(Text("Cancel", bundle: .module))
        }
        .padding(6)
        .glassEffect(.regular.interactive(), in: .capsule)
    }
}

public struct ResetViewButton: View {
    var action: () -> Void
    public init(action: @escaping () -> Void) { self.action = action }
    public var body: some View {
        Button(action: action) {
            Image(systemName: "scope").frame(width: 44, height: 44)
        }
        .buttonStyle(.plain)
        .accessibilityShowsLargeContentViewer()
        .glassEffect(.regular.interactive(), in: .circle)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .accessibilityLabel(Text("Reset view", bundle: .module))
        .help(Text("Reset view (⌘0)", bundle: .module))
    }
}

extension GizmoMode {
    var systemImage: String {
        switch self {
        case .move: "arrow.up.and.down.and.arrow.left.and.right"
        case .rotate: "rotate.3d"
        case .scale: "arrow.up.left.and.arrow.down.right"
        }
    }

    public var label: Text {
        switch self {
        case .move: Text("Move (M)", bundle: .module)
        case .rotate: Text("Rotate (R)", bundle: .module)
        case .scale: Text("Scale (S)", bundle: .module)
        }
    }
}
#endif
