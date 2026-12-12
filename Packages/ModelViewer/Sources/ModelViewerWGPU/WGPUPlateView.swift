// SPDX-License-Identifier: AGPL-3.0-only
#if os(iOS) && canImport(ViewportKitRender)
import SwiftUI
import ModelViewer
import ViewportKitRender

/// Hands the app's `PlateCanvas` the wgpu plate: `.environment(\.wgpuPlateView, WGPUPlate.view)`.
public enum WGPUPlate {
    @MainActor public static let view: @MainActor (PlateEditor, Bool) -> AnyView = { editor, showsFrameTimes in
        AnyView(WGPUPlateView(editor: editor, showsFrameTimes: showsFrameTimes))
    }
}

/// The plate's 3D view drawn with wgpu: a `RenderSurface` kept in step with the editor.
/// `PlateCanvas` puts the same input, overlays and accessibility over it as over RealityKit.
struct WGPUPlateView: View {
    let editor: PlateEditor
    let showsFrameTimes: Bool
    @State private var holder = SceneHolder()
    @State private var meter = FrameMeter()

    var body: some View {
        let _ = editor.revision
        if let scene = holder.scene {
            RenderSurface(scene: scene.scene, onFrame: showsFrameTimes ? { meter.record($0) } : nil) { [weak editor] _ in
                editor.map { WGPUCanvasScene.frame($0.camera, size: $0.viewport) }
            }
            .onAppear {
                editor.onCameraChange = { [weak editor, weak scene] in
                    guard let editor, let scene else { return }
                    scene.syncView(editor)
                    scene.scene.onChange?()
                }
            }
            .onChange(of: editor.revision, initial: true) {
                scene.palette.accent = WGPUCanvasScene.Palette.linear(accent: .accentColor)
                scene.sync(editor)
            }
            .overlay(alignment: .topLeading) {
                if showsFrameTimes { FrameTimesLabel(meter: meter).padding(.top, 64) }
            }
        } else {
            ContentUnavailableView {
                Label { Text("The wgpu renderer has no GPU", bundle: .module) } icon: { Image(systemName: "cube.transparent") }
            } description: {
                Text("Choose RealityKit in Settings › Developer › Plate renderer.", bundle: .module)
            }
        }
    }
}

/// Makes the scene once, when the view first draws (a `@State` initial value is evaluated
/// every time the view is recreated).
@MainActor
private final class SceneHolder {
    lazy var scene: WGPUCanvasScene? = WGPUCanvasScene()
}

/// Frame times of the last second: what the draw call cost on the CPU, and frames drawn.
@MainActor @Observable
final class FrameMeter {
    private(set) var frames = 0
    private(set) var medianMilliseconds = 0.0
    private(set) var worstMilliseconds = 0.0
    @ObservationIgnored private var window: [Double] = []
    @ObservationIgnored private var started = CACurrentMediaTime()

    func record(_ seconds: Double) {
        window.append(seconds * 1000)
        let now = CACurrentMediaTime()
        guard now - started >= 1 else { return }
        let sorted = window.sorted()
        frames = sorted.count
        medianMilliseconds = sorted[sorted.count / 2]
        worstMilliseconds = sorted.last ?? 0
        window.removeAll(keepingCapacity: true)
        started = now
    }
}

private struct FrameTimesLabel: View {
    let meter: FrameMeter

    var body: some View {
        Text(verbatim: String(format: "wgpu · %d fps · draw %.1f ms (worst %.1f)", meter.frames, meter.medianMilliseconds, meter.worstMilliseconds))
            .font(.caption.monospacedDigit())
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(.regularMaterial, in: .capsule)
            .padding(12)
            .accessibilityHidden(true)
    }
}

extension WGPUCanvasScene.Palette {
    /// A SwiftUI colour as linear RGBA, resolved in the dark appearance the canvas uses.
    static func linear(accent color: Color) -> SIMD4<Float> {
        let r = color.resolve(in: EnvironmentValues())
        return SIMD4(r.linearRed, r.linearGreen, r.linearBlue, r.opacity)
    }
}
#endif
