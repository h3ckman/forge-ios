// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// Every switch SwiftUI can apply from inside an app, live. Reduce Transparency and Bold Text
/// come only from the device's Settings, so the sheet says so rather than pretending.
struct EnvironmentSheet: View {
    @Environment(GallerySettings.self) private var settings
    @Environment(\.dismiss) private var dismiss
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        @Bindable var settings = settings
        NavigationStack {
            Form {
                Section {
                    Picker(selection: $settings.appearance) {
                        ForEach(GallerySettings.Appearance.allCases) { Text($0.name).tag($0) }
                    } label: {
                        Label("Appearance", systemImage: "circle.lefthalf.filled")
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("environment.appearance")

                    Picker(selection: $settings.theme) {
                        ForEach(GallerySettings.Theme.allCases) { Text($0.name).tag($0) }
                    } label: {
                        Label("Theme", systemImage: "paintbrush")
                    }
                    .accessibilityIdentifier("environment.theme")
                } footer: {
                    Text("System shows each control as iOS draws it. Thingforge sets only the tint, for now; the full theme comes in Phase 0b.")
                }

                Section {
                    ComplexionPlaceholder()
                } header: {
                    Text("Complexion")
                } footer: {
                    Text("The candidates arrive in Phase 0b, as preview cards here, until one is chosen.")
                }

                Section {
                    TextSizeSlider(size: $settings.textSize)
                } header: {
                    Text("Text Size")
                }

                Section {
                    Picker(selection: $settings.contrast) {
                        ForEach(GallerySettings.Contrast.allCases) { Text($0.name).tag($0) }
                    } label: {
                        Label("Contrast", systemImage: "circle.righthalf.filled.inverse")
                    }
                    .accessibilityIdentifier("environment.contrast")
                    Picker(selection: $settings.direction) {
                        ForEach(GallerySettings.Direction.allCases) { Text($0.name).tag($0) }
                    } label: {
                        Label("Direction", systemImage: "arrow.left.arrow.right")
                    }
                    .accessibilityIdentifier("environment.direction")
                    Picker(selection: $settings.language) {
                        ForEach(SampleLanguage.allCases) { Text($0.name).tag($0) }
                    } label: {
                        Label("Language", systemImage: "character.bubble")
                    }
                    .accessibilityIdentifier("environment.language")
                } footer: {
                    Text("Language changes the sample text only. Arabic reads right to left on its own.")
                }

                Section {
                    if sizeClass == .regular {
                        Picker(selection: $settings.stageWidth) {
                            ForEach(GallerySettings.StageWidth.allCases) { Text($0.name).tag($0) }
                        } label: {
                            Label("Width", systemImage: "arrow.left.and.right.square")
                        }
                        .accessibilityIdentifier("environment.width")
                    }
                } footer: {
                    if sizeClass == .regular { Text("Width narrows the stage to test layouts.") }
                }

                Section {
                    MotionSpeedControl(speed: $settings.motionSpeed, reduced: $settings.motionReduced)
                } header: {
                    Text("Motion")
                } footer: {
                    Text("The speed of our own animations, from Slow (five times slower) to twice; iOS's own motion follows the device. Reduced plays their Reduce Motion version, and the device's Reduce Motion always wins.")
                }

                Section {
                    LabeledContent {
                        Text("In Settings")
                    } label: {
                        Label("Reduce Transparency", systemImage: "square.on.square.intersection.dashed")
                    }
                    LabeledContent {
                        Text("In Settings")
                    } label: {
                        Label("Bold Text", systemImage: "bold")
                    }
                } footer: {
                    Text("SwiftUI can't change these inside an app. Turn them on in Settings › Accessibility › Display & Text Size.")
                }

                Section {
                    Button("Reset to Device", systemImage: "arrow.counterclockwise", role: .destructive) {
                        settings.resetToDevice()
                    }
                    .disabled(settings.isDevice)
                }
            }
            .navigationTitle("Environment")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", systemImage: "checkmark") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationBackgroundInteraction(.enabled(upThrough: .medium))
    }
}

/// A slider through the twelve text sizes, with their names, and Device to follow the device.
private struct TextSizeSlider: View {
    @Binding var size: DynamicTypeSize?
    @Environment(\.dynamicTypeSize) private var current

    private let sizes = DynamicTypeSize.allCases

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            HStack {
                Text((size ?? current).name).font(.headline)
                Spacer()
                Button("Device") { size = nil }
                    .disabled(size == nil)
                    .buttonStyle(.borderless)
            }
            Slider(value: Binding(get: { Double(sizes.firstIndex(of: size ?? current) ?? 3) },
                                  set: { size = sizes[Int($0.rounded())] }),
                   in: 0...Double(sizes.count - 1), step: 1) {
                Text("Text Size")
            } minimumValueLabel: {
                Image(systemName: "textformat.size.smaller")
            } maximumValueLabel: {
                Image(systemName: "textformat.size.larger")
            }
            .accessibilityValue(Text((size ?? current).name))
            .accessibilityIdentifier("environment.textSize")
            Text("Aa · The quick nozzle jumps over the lazy bed.")
                .font(.body)
                .foregroundStyle(.secondary)
        }
    }
}

/// Phase 0b's complexions: three outlined cards that say they're coming.
private struct ComplexionPlaceholder: View {
    var body: some View {
        HStack(spacing: Tokens.Spacing.s) {
            ForEach(0..<3, id: \.self) { _ in
                RoundedRectangle(cornerRadius: Tokens.Radius.m)
                    .strokeBorder(.separator, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    .frame(height: 56)
                    .overlay { Image(systemName: "swatchpalette").foregroundStyle(.tertiary) }
            }
        }
        .accessibilityElement()
        .accessibilityLabel(Text("Complexions arrive in Phase 0b"))
    }
}

/// Our animations' speed, from Slow to twice, with presets, and Reduced. Shared by the
/// Environment sheet and Settings › Developer.
struct MotionSpeedControl: View {
    @Binding var speed: Double
    @Binding var reduced: Bool

    private static let presets: [(LocalizedStringResource, Double)] = [("Slow", MotionPolicy.slowSpeed), ("½×", 0.5), ("Normal", 1), ("2×", 2)]

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            HStack {
                Label("Speed", systemImage: "gauge.with.dots.needle.50percent")
                Spacer()
                Text(MotionPolicy(speed: speed).name).monospacedDigit().foregroundStyle(.secondary)
            }
            Slider(value: $speed, in: MotionPolicy.slowSpeed...2, step: 0.05) {
                Text("Speed")
            } minimumValueLabel: {
                Image(systemName: "tortoise")
            } maximumValueLabel: {
                Image(systemName: "hare")
            }
            .disabled(reduced)
            .accessibilityValue(Text(MotionPolicy(speed: speed).name))
            .accessibilityIdentifier("environment.motionSpeed")
            HStack(spacing: Tokens.Spacing.s) {
                ForEach(Self.presets, id: \.1) { name, value in
                    Button { speed = value } label: { Text(name).frame(maxWidth: .infinity) }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .disabled(reduced || speed == value)
                }
            }
        }
        Toggle(isOn: $reduced) {
            Label("Reduced", systemImage: "figure.stand")
        }
        .accessibilityIdentifier("environment.motionReduced")
    }
}
