// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// Settings › Appearance: Tune's switches as a settings page. Both read and
/// write the same `GallerySettings`, so a change in one shows in the other at once.
struct AppearanceSettings: View {
    @Environment(GallerySettings.self) private var settings
    @Environment(\.windowSizeClass) private var sizeClass

    var body: some View {
        @Bindable var settings = settings
        Form {
            Section {
                Picker(selection: $settings.appearance.animation()) {
                    ForEach(GallerySettings.Appearance.allCases) { Text($0.name).tag($0) }
                } label: {
                    Text("Appearance")
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
                .accessibilityIdentifier("settings.appearance.mode")
            } footer: {
                Text("Light and Dark override the device for the whole Gallery; Device follows it.")
            }

            Section {
                Picker(selection: $settings.theme.animation()) {
                    ForEach(GallerySettings.Theme.allCases) { Text($0.name).tag($0) }
                } label: {
                    Label("Theme", systemImage: "paintbrush")
                }
                .accessibilityIdentifier("settings.appearance.theme")
            } footer: {
                Text("Thingforge is the app as it ships, with its ember accent. System tints each control in iOS's own blue, switches too.")
            }

            Section {
                Picker(selection: $settings.textSize) {
                    Text("Device").tag(DynamicTypeSize?.none)
                    ForEach(DynamicTypeSize.allCases, id: \.self) { size in
                        Text(size.name).tag(Optional(size))
                    }
                } label: {
                    Label("Text Size", systemImage: "textformat.size")
                }
                .pickerStyle(.navigationLink)
                .accessibilityIdentifier("settings.appearance.textSize")
                Picker(selection: $settings.contrast) {
                    ForEach(GallerySettings.Contrast.allCases) { Text($0.name).tag($0) }
                } label: {
                    Label("Contrast", systemImage: "circle.righthalf.filled.inverse")
                }
                .accessibilityIdentifier("settings.appearance.contrast")
            } header: {
                Text("Text and Contrast")
            } footer: {
                Text("Text Size runs through all twelve sizes, the accessibility sizes included. Increased Contrast is what the device's Increase Contrast turns on.")
            }

            Section {
                Picker(selection: $settings.direction) {
                    ForEach(GallerySettings.Direction.allCases) { Text($0.name).tag($0) }
                } label: {
                    Label("Direction", systemImage: "arrow.left.arrow.right")
                }
                .accessibilityIdentifier("settings.appearance.direction")
                Picker(selection: $settings.language) {
                    ForEach(SampleLanguage.allCases) { Text($0.name).tag($0) }
                } label: {
                    Label("Language", systemImage: "character.bubble")
                }
                .accessibilityIdentifier("settings.appearance.language")
            } header: {
                Text("Language and Direction")
            } footer: {
                Text("Language changes the sample text only. Arabic reads right to left on its own.")
            }

            ConditionsSections()

            if sizeClass == .regular {
                Section {
                    Picker(selection: $settings.stageWidth) {
                        ForEach(GallerySettings.StageWidth.allCases) { Text($0.name).tag($0) }
                    } label: {
                        Label("Stage Width", systemImage: "arrow.left.and.right.square")
                    }
                    .accessibilityIdentifier("settings.appearance.width")
                } footer: {
                    Text("Narrows the stage to test an entry's compact and regular layouts in a big window.")
                }
            }

            Section {
                MotionSpeedControl(speed: $settings.motionSpeed, reduced: $settings.motionReduced)
            } header: {
                Text("Motion")
            } footer: {
                Text("The speed of our own animations, from Slow (five times slower) to twice; iOS's own motion follows the device. Reduced plays their Reduce Motion version, and the device's Reduce Motion always wins.")
            }

            Section {
                Button("Reset to Device", systemImage: "arrow.counterclockwise", role: .destructive) {
                    settings.resetToDevice()
                }
                .disabled(settings.isDevice)
                .accessibilityIdentifier("settings.appearance.reset")
            } footer: {
                Text("Puts every switch back to what the device has.")
            }
        }
        .navigationTitle("Appearance")
        .navigationBarTitleDisplayMode(.inline)
    }
}
