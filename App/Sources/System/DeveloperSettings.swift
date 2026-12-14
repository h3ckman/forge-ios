// SPDX-License-Identifier: AGPL-3.0-only
import CaptureKit
import ModelViewer
import SwiftUI

/// Switches for checking work in progress on a device, and the RealityKit plate to compare
/// with the wgpu one or to fall back on (forge D-56).
struct DeveloperSettingsSection: View {
    @AppStorage(PlateRenderer.usesRealityKitKey) private var usesRealityKit = false
    @AppStorage(PlateRenderer.frameTimesKey) private var showsFrameTimes = false
    @AppStorage(ARCamera.tapToFocusKey) private var tapToFocus = false

    var body: some View {
        Section {
            Toggle("Use RealityKit Plate", isOn: $usesRealityKit)
            if !usesRealityKit {
                Toggle("Show Frame Times", isOn: $showsFrameTimes)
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
            Text("The plate draws with ViewportKit's wgpu renderer. Use RealityKit Plate draws it with RealityKit instead, from the next Workspace you open.")
        }
    }
}
