// SPDX-License-Identifier: AGPL-3.0-only
import CaptureKit
import ForgeUI
import ModelViewer
import SwiftUI

/// Settings › Developer: the overhaul's switch, the plate's renderer and the switches for
/// checking work in progress on a device (forge D-56, D-67), each explained under its title.
struct SettingsDeveloperSection: View {
    @AppStorage(PlateRenderer.usesRealityKitKey) private var usesRealityKit = false
    @AppStorage(PlateRenderer.frameTimesKey) private var showsFrameTimes = false
    @AppStorage(ARCamera.tapToFocusKey) private var tapToFocus = false
    @AppStorage(OverhaulSwitch.rebuilt.rawValue) private var rebuiltPhase1 = false
    @Environment(ProblemReports.self) private var problems

    var body: some View {
        Section {
            Toggle(isOn: $rebuiltPhase1) {
                Text(OverhaulSwitch.rebuilt.title)
                Text("Shows the Printer tab, printer setup, Settings and the welcome as they're being rebuilt on the design baseline.")
            }
            .accessibilityIdentifier("developer.overhaul-rebuilt")
        } header: {
            Text("Developer")
        } footer: {
            Text("Work in progress: turn it off to see the app as it ships.")
        }
        Section {
            Toggle(isOn: $usesRealityKit) {
                Text("Use RealityKit Plate")
                Text("Draws the plate with RealityKit instead of ViewportKit's wgpu renderer, from the next plate you open.")
            }
            .accessibilityIdentifier("developer.realitykit")
            if !usesRealityKit {
                Toggle(isOn: $showsFrameTimes) {
                    Text("Show Frame Times")
                    Text("How long the wgpu plate takes to draw each frame, over the plate.")
                }
                .accessibilityIdentifier("developer.frame-times")
            }
            // Device check D4 (docs/plans/create-camera.md): does tracking hold while it refocuses?
            Toggle(isOn: $tapToFocus) {
                Text("Tap to Focus in Part")
                Text("A tap in Create's Part camera refocuses it, to check that tracking holds.")
            }
            .accessibilityIdentifier("developer.tap-to-focus")
            #if DEBUG
            NavigationLink("Record Camera Frames", value: SettingsRoute.recordFrames)
            NavigationLink(value: SettingsRoute.animationSpeed) {
                LabeledContent("Animation Speed") { Text(AnimationSpeed.current.name) }
            }
            #endif
            // MetricKit reports only on a device, a day later; this fills Problem Reports now.
            Button("Add Sample Problem Reports") {
                Task { await ProblemReportSamples.add(to: problems) }
            }
        } footer: {
            Text("The plate draws with ViewportKit's wgpu renderer unless Use RealityKit Plate is on.")
        }
    }
}
