// SPDX-License-Identifier: AGPL-3.0-only
#if os(iOS)
import RealityKit
import SwiftUI
import UIKit

/// The plate in 3D: bed, build volume, objects, and gizmos, driven by a `PlateEditor`
/// (forge docs/ui-design.md, "PlateCanvas"). Knows nothing about where it sits: the Workspace
/// puts it full screen on a phone or between the navigator and the inspector on an iPad.
public struct PlateCanvas: View {
    @Bindable var editor: PlateEditor
    @State private var scene = CanvasScene()
    @State private var isLoading = false
    @AppStorage(PlateRenderer.defaultsKey) private var renderer = PlateRenderer.realityKit
    @AppStorage(PlateRenderer.frameTimesKey) private var showsFrameTimes = false
    @Environment(\.wgpuPlateView) private var wgpuPlateView
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var focused: Bool

    public init(editor: PlateEditor) {
        self.editor = editor
    }

    public var body: some View {
        // Reading `revision` makes every editor change redraw. Camera steps don't change it:
        // they go straight to the scene through `onCameraChange`.
        let _ = editor.revision
        ZStack {
            view3D
                .accessibilityHidden(true)
            CanvasInput(editor: editor, onResetView: resetView)
                .accessibilityHidden(true)
        }
        .background(Color(white: 0.12))
        .onGeometryChange(for: CGSize.self) { $0.size } action: { editor.viewport = $0 }
        .overlay(alignment: .top) { readout }
        .overlay {
            if isLoading {
                ProgressView { Text("Loading model…", bundle: .module) }
                    .padding()
                    .background(.regularMaterial, in: .rect(cornerRadius: 12))
            }
        }
        .focusable()
        .focused($focused)
        .focusEffectDisabled()
        .onKeyPress(phases: [.down, .repeat], action: key)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Plate", bundle: .module))
        .accessibilityValue(accessibilitySummary)
        .accessibilityAddTraits(.allowsDirectInteraction)
        .accessibilityActions { accessibilityActions }
    }

    /// The 3D view under the input layer: RealityKit, or wgpu when Settings › Developer picks it.
    @ViewBuilder private var view3D: some View {
        if renderer == .wgpu, let wgpuPlateView {
            wgpuPlateView(editor, showsFrameTimes)
        } else {
            realityView
        }
    }

    private var realityView: some View {
        RealityView { content in
            content.camera = .virtual
            content.add(scene.anchor)
            scene.onLoadingChange = { isLoading = $0 }
            editor.onCameraChange = { [weak editor, weak scene] in
                guard let editor, let scene else { return }
                scene.syncView(editor)
            }
        } update: { _ in
            scene.sync(editor, accent: UIColor(Color.accentColor))
        }
    }

    @ViewBuilder private var readout: some View {
        if let text = editor.dragReadout, !text.isEmpty {
            Text(text)
                .font(.callout.monospacedDigit().weight(.semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(.regularMaterial, in: .capsule)
                .padding(.top, 12)
                .accessibilityHidden(true)
        }
    }

    private func resetView() { editor.goHome(animated: !reduceMotion) }

    // MARK: Keyboard (forge docs/ui-design.md: arrows nudge, ⌥ arrows orbit, ⇧ arrows pan)

    private func key(_ press: KeyPress) -> KeyPress.Result {
        let m = press.modifiers
        let arrows: [KeyEquivalent: SIMD2<Double>] = [.leftArrow: [-1, 0], .rightArrow: [1, 0], .upArrow: [0, 1], .downArrow: [0, -1]]
        if let d = arrows[press.key] {
            if m.contains(.option) {
                editor.orbit(yaw: -d.x * .pi / 12, pitch: d.y * .pi / 12)
            } else if m.contains(.shift) {
                let step = Double(editor.viewport.height) * 0.05
                editor.pan(dx: -d.x * step, dy: d.y * step)
            } else if editor.selection != nil {
                editor.nudge(dx: d.x, dy: d.y)
            } else {
                return .ignored
            }
            return .handled
        }
        guard m.isEmpty || m == .shift else { return .ignored }
        switch press.characters.lowercased() {
        case "m": editor.mode = .move
        case "r": editor.mode = .rotate
        case "s": editor.mode = .scale
        case "f": if editor.selection != nil { editor.isPickingFace.toggle() }
        default:
            if press.key == .escape {
                if editor.isPickingFace { editor.isPickingFace = false } else { editor.selection = nil }
            } else if press.key == .delete || press.key == .deleteForward, let id = editor.selection {
                editor.remove(id)
            } else {
                return .ignored
            }
        }
        return .handled
    }

    // MARK: VoiceOver

    private var accessibilitySummary: Text {
        let count = editor.plate.objects.count
        guard let o = editor.selectedObject else {
            return Text("\(count) objects, none selected", bundle: .module)
        }
        let s = o.size
        let size = String(format: "%.0f × %.0f × %.0f", s.x, s.y, s.z)
        let fits = editor.fit(of: o.id).fits
        return fits
            ? Text("\(count) objects. \(o.name) selected, \(size) millimeters.", bundle: .module)
            : Text("\(count) objects. \(o.name) selected, \(size) millimeters. Outside the build volume.", bundle: .module)
    }

    @ViewBuilder private var accessibilityActions: some View {
        Button { selectNext() } label: { Text("Select next object", bundle: .module) }
        if let id = editor.selection {
            Button { editor.rotate(id, degrees: 90, about: .z) } label: {
                Text("Rotate 90 degrees", bundle: .module)
            }
            Button { editor.autoLayFlat(id) } label: { Text("Lay flat", bundle: .module) }
            Button { editor.center(id) } label: { Text("Center on bed", bundle: .module) }
        }
        Button { resetView() } label: { Text("Reset view", bundle: .module) }
    }

    private func selectNext() {
        let ids = editor.plate.objects.map(\.id)
        guard !ids.isEmpty else { return }
        let i = editor.selection.flatMap { ids.firstIndex(of: $0) }.map { ($0 + 1) % ids.count } ?? 0
        editor.selection = ids[i]
    }
}
#endif
