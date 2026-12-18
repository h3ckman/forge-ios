// SPDX-License-Identifier: AGPL-3.0-only
#if DEBUG
import ForgeUI
import SwiftUI

/// Settings › Developer › Animation Speed: the speed of Thingforge's own animations, from Slow
/// (five times slower) to twice, and Reduced, with the printed mark to watch. iOS's own
/// motion follows the device. Debug builds only.
struct SettingsAnimationSpeedView: View {
    @AppStorage(AnimationSpeed.speedKey) private var speed = 1.0
    @AppStorage(AnimationSpeed.reducedKey) private var reduced = false

    private static let presets: [(LocalizedStringResource, Double)] = [("Slow", MotionPolicy.slowSpeed), ("½×", 0.5), ("Normal", 1), ("2×", 2)]

    var body: some View {
        Form {
            Section {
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
                .accessibilityIdentifier("developer.motion-speed")
                Picker("Presets", selection: $speed) {
                    ForEach(Self.presets, id: \.1) { name, value in Text(name).tag(value) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .accessibilityIdentifier("developer.motion-presets")
            }
            .disabled(reduced)
            Section {
                Toggle(isOn: $reduced) {
                    Label {
                        Text("Reduced")
                        Text("Plays their Reduce Motion version.")
                    } icon: {
                        Image(systemName: "figure.stand")
                    }
                }
                .accessibilityIdentifier("developer.motion-reduced")
            } footer: {
                Text("The speed of Thingforge's own animations, such as the printed mark; iOS's own motion follows the device, and the device's Reduce Motion always wins. Debug builds only: release builds always run at 1×.")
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
#endif
