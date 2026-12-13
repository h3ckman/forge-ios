// SPDX-License-Identifier: AGPL-3.0-only
import CaptureKit
import ModelViewer
import SwiftUI

/// Switches for checking work in progress on a device: what draws the plate (forge D-56,
/// docs/plate-wgpu-device-gate.md). It goes once the wgpu plate's device check decides.
struct DeveloperSettingsSection: View {
    @AppStorage(PlateRenderer.defaultsKey) private var renderer = PlateRenderer.realityKit
    @AppStorage(PlateRenderer.frameTimesKey) private var showsFrameTimes = false
    @AppStorage(ARCamera.tapToFocusKey) private var tapToFocus = false

    var body: some View {
        Section {
            Picker("Plate renderer", selection: $renderer) {
                Text("RealityKit").tag(PlateRenderer.realityKit)
                Text("wgpu").tag(PlateRenderer.wgpu)
            }
            if renderer == .wgpu {
                Toggle("Show frame times", isOn: $showsFrameTimes)
            }
            // Device check D4 (docs/plans/create-camera.md): does tracking hold while it refocuses?
            Toggle("Tap to Focus in Part", isOn: $tapToFocus)
            #if DEBUG
            NavigationLink("Record Camera Frames") { FrameRecorderView() }
            #endif
            // MetricKit reports only on a device, a day later; this fills Problem Reports now.
            Button("Add Sample Problem Reports") {
                Task { await ProblemReportSamples.add(to: .shared) }
            }
        } header: {
            Text("Developer")
        } footer: {
            Text("wgpu draws the plate with ViewportKit's renderer, which is being checked before it replaces RealityKit.")
        }
    }
}
