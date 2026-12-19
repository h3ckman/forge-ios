// SPDX-License-Identifier: AGPL-3.0-only
import CaptureKit
import ForgeUI
import ModelViewer
import SwiftUI

/// Switches for checking work in progress on a device, and the RealityKit plate to compare
/// with the wgpu one or to fall back on (forge D-56).
struct DeveloperSettingsSection: View {
    @AppStorage(PlateRenderer.usesRealityKitKey) private var usesRealityKit = false
    @AppStorage(PlateRenderer.frameTimesKey) private var showsFrameTimes = false
    @AppStorage(ARCamera.tapToFocusKey) private var tapToFocus = false
    @AppStorage(OverhaulSwitch.rebuilt.rawValue) private var rebuiltPhase1 = false

    var body: some View {
        Section {
            Toggle(isOn: $rebuiltPhase1) {
                Text(OverhaulSwitch.rebuilt.title)
            }
            .accessibilityIdentifier("developer.overhaul-rebuilt")
        } footer: {
            Text("Shows the Printer tab, printer setup, Settings and the welcome as they're being rebuilt on the design baseline. Work in progress: turn it off to see the app as it ships.")
        }
        Section {
            Toggle("Use RealityKit Plate", isOn: $usesRealityKit)
            if !usesRealityKit {
                Toggle("Show Frame Times", isOn: $showsFrameTimes)
            }
            // Device check D4 (docs/plans/create-camera.md): does tracking hold while it refocuses?
            Toggle("Tap to Focus in Part", isOn: $tapToFocus)
            #if DEBUG
            NavigationLink("Record Camera Frames") { FrameRecorderView() }
            NavigationLink {
                AnimationSpeedSettings()
            } label: {
                LabeledContent("Animation Speed") { Text(AnimationSpeed.current.name) }
            }
            #endif
            // MetricKit reports only on a device, a day later; this fills Problem Reports now.
            Button("Add Sample Problem Reports") {
                Task { await ProblemReportSamples.add(to: .shared) }
            }
        } header: {
            Text("Developer")
        } footer: {
            Text("The plate draws with ViewportKit's wgpu renderer. Use RealityKit Plate draws it with RealityKit instead, from the next plate you open.")
        }
    }
}

/// Our own animations' speed, for studying a transition on a device (forge
/// `docs/research/printed-icon.md`, "Animation speed"). Debug builds only: release and
/// TestFlight builds always run at 1×, with the device's Reduce Motion.
enum AnimationSpeed {
    static let speedKey = "developer.motionSpeed"
    static let reducedKey = "developer.motionReduced"

    /// The policy saved in Settings › Developer › Animation Speed.
    static var current: MotionPolicy {
        #if DEBUG
        let defaults = UserDefaults.standard
        let speed = defaults.object(forKey: speedKey) as? Double ?? 1
        return MotionPolicy(speed: speed, reduced: defaults.bool(forKey: reducedKey))
        #else
        return .standard
        #endif
    }
}

extension MotionPolicy {
    /// "Reduced", "Slow", "Normal" or the speed: "0.5×".
    var name: String {
        if reduced { return String(localized: "Reduced", comment: "Animation speed: our animations play their Reduce Motion version") }
        if speed == 1 { return String(localized: "Normal", comment: "Animation speed: as designed") }
        if speed == MotionPolicy.slowSpeed { return String(localized: "Slow", comment: "Animation speed: five times slower") }
        return "\(speed.formatted(.number.precision(.fractionLength(0...2))))×"
    }
}

extension View {
    /// The motion policy for the whole app: our animations at 1× with the device's Reduce
    /// Motion, or in debug builds at the speed set in Settings › Developer › Animation Speed.
    func appMotionPolicy() -> some View {
        modifier(AppMotionPolicy())
    }
}

private struct AppMotionPolicy: ViewModifier {
    #if DEBUG
    @AppStorage(AnimationSpeed.speedKey) private var speed = 1.0
    @AppStorage(AnimationSpeed.reducedKey) private var reduced = false
    #endif

    func body(content: Content) -> some View {
        #if DEBUG
        content.motionPolicy(speed: speed, reduced: reduced)
        #else
        content.motionPolicy()
        #endif
    }
}

#if DEBUG
/// Settings › Developer › Animation Speed: the speed of our own animations, from Slow (five
/// times slower) to twice, and Reduced. iOS's own motion follows the device.
struct AnimationSpeedSettings: View {
    @AppStorage(AnimationSpeed.speedKey) private var speed = 1.0
    @AppStorage(AnimationSpeed.reducedKey) private var reduced = false

    private static let presets: [(LocalizedStringResource, Double)] = [("Slow", MotionPolicy.slowSpeed), ("½×", 0.5), ("Normal", 1), ("2×", 2)]

    var body: some View {
        Form {
            Section {
                VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                    LabeledContent {
                        Text(MotionPolicy(speed: speed).name).monospacedDigit()
                    } label: {
                        Label("Speed", systemImage: "gauge.with.dots.needle.50percent")
                    }
                    Slider(value: $speed, in: MotionPolicy.slowSpeed...2, step: 0.05) {
                        Text("Speed")
                    } minimumValueLabel: {
                        Image(systemName: "tortoise").accessibilityLabel(Text("Slower"))
                    } maximumValueLabel: {
                        Image(systemName: "hare").accessibilityLabel(Text("Faster"))
                    }
                    .accessibilityValue(Text(MotionPolicy(speed: speed).name))
                    .accessibilityIdentifier("developer.motionSpeed")
                    HStack(spacing: Tokens.Spacing.s) {
                        ForEach(Self.presets, id: \.1) { name, value in
                            Button { speed = value } label: { Text(name).frame(maxWidth: .infinity) }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .disabled(speed == value)
                        }
                    }
                }
                .disabled(reduced)
                Toggle(isOn: $reduced) {
                    Label("Reduced", systemImage: "figure.stand")
                }
                .accessibilityIdentifier("developer.motionReduced")
            } footer: {
                Text("The speed of Thingforge's own animations, such as the printed mark; iOS's own motion follows the device. Reduced plays their Reduce Motion version, and the device's Reduce Motion always wins. Debug builds only: release builds always run at 1×.")
            }

            Section {
                PrintedMark()
                    .frame(width: 120, height: 120)
                    .frame(maxWidth: .infinity)
                    .id("\(speed)-\(reduced)")
                    .accessibilityHidden(true)
                Button("Reset to Normal", systemImage: "arrow.counterclockwise") {
                    speed = 1
                    reduced = false
                }
                .disabled(speed == 1 && !reduced)
            } header: {
                Text("Preview")
            }
        }
        .navigationTitle("Animation Speed")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    NavigationStack { AnimationSpeedSettings() }.appMotionPolicy()
}
#endif
