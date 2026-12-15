// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension FormsAndInputEntries {
    static let sliders = GalleryEntry(
        id: "native.sliders", name: "Sliders",
        summary: "Sets a value by feel along a range: fan speed, flow, print speed.",
        group: .formsAndInput, layer: .native,
        variants: [
            Variant("plain", "Plain"),
            Variant("value-labels", "With end labels"),
            Variant("ticks", "With ticks"),
            Variant("neutral", "With a neutral value"),
            Variant("stepped", "Stepped"),
            Variant("limited", "With a limit"),
        ],
        states: [.full, .disabled],
        controls: [.textLength, .toggle("value", "Show the value", true), .toggle("footer", "Explain it", true)],
        rules: [35, 42, 43],
        builtFrom: ["Slider", "minimumValueLabel:", "maximumValueLabel:", "ticks: { SliderTick(_:_:) }",
                    "neutralValue:", "step:", "tick:", "enabledBounds:", ".accessibilityValue"],
        usedIn: ["Printer controls", "Slicing settings", "Layer preview"],
        whenToUse: """
            A value where the feel matters more than the exact number: the part-cooling fan, print speed, flow \
            while a print runs. Show the value beside the label in its unit. Ticks name a few stops the knob \
            snaps to; a neutral value fills the track out from "normal"; steps keep layer heights on the sizes \
            a nozzle can print; a limit shows the whole scale but stops where the printer does.
            """,
        whenNotToUse: """
            When the exact number matters most (a text field or a stepper, or pair one with the slider), for \
            choosing among unrelated options (a picker), or for a value that applies only after a confirmation.
            """,
        motion: """
            The knob turns into a glass lens while it's dragged and settles back on release; steps and ticks \
            tick softly as it snaps. With Reduce Motion the lens appears without growing; the fill still \
            follows the finger.
            """,
        snippet: """
            Slider(value: $flow, in: 80...120, neutralValue: 100) {
                Text("Flow")
            }
            .accessibilityValue(Text(flow / 100, format: .percent))
            """,
        stage: .inline(minHeight: 240)
    ) { context in
        SlidersStage(context: context)
    }
}

private struct SlidersStage: View {
    let context: EntryContext
    @State private var fan = 60.0
    @State private var speed = 100.0
    @State private var fanStop = 50.0
    @State private var flow = 104.0
    @State private var layer = 0.2
    @State private var limited = 120.0

    var body: some View {
        Form {
            Section {
                slider
            } header: {
                Text(context.text("Ender 3 Pro"))
            } footer: {
                if context.flag("footer") { Text(footer) }
            }
        }
        .formsStageHeight(200)
        .disabled(context.state == .disabled)
    }

    @ViewBuilder private var slider: some View {
        switch context.variant {
        case "value-labels":
            row(context.text("Print speed"), value: Text(speed / 100, format: .percent)) {
                Slider(value: $speed, in: 50...200) {
                    Text(context.text("Print speed"))
                } minimumValueLabel: {
                    Image(systemName: "tortoise").accessibilityLabel(Text(context.text("Slower")))
                } maximumValueLabel: {
                    Image(systemName: "hare").accessibilityLabel(Text(context.text("Faster")))
                }
                .accessibilityValue(Text(speed / 100, format: .percent))
                .accessibilityIdentifier(context.id("speed"))
            }
        case "ticks":
            row(context.text("Part-cooling fan"), value: Text(fanStop / 100, format: .percent)) {
                Slider(value: $fanStop, in: 0...100, label: { Text(context.text("Part-cooling fan")) }, ticks: {
                    SliderTick(context.text("Off"), 0.0)
                    SliderTick(context.text("Half"), 50.0)
                    SliderTick(context.text("Full"), 100.0)
                })
                .accessibilityValue(Text(fanStop / 100, format: .percent))
                .accessibilityIdentifier(context.id("fan-stops"))
            }
        case "neutral":
            row(context.text("Flow"), value: Text(flow / 100, format: .percent)) {
                Slider(value: $flow, in: 80...120, neutralValue: 100) {
                    Text(context.text("Flow"))
                }
                .accessibilityValue(Text(flow / 100, format: .percent))
                .accessibilityIdentifier(context.id("flow"))
            }
        case "stepped":
            row(context.text("Layer height"), value: Text("\(layer, format: .number.precision(.fractionLength(2))) mm")) {
                Slider(value: $layer, in: 0.08...0.32, step: 0.04, label: { Text(context.text("Layer height")) },
                       tick: { SliderTick($0) })
                    .accessibilityValue(Text("\(layer, format: .number.precision(.fractionLength(2))) millimetres"))
                    .accessibilityIdentifier(context.id("layer-height"))
            }
        case "limited":
            row(context.text("Speed"), value: Text(limited / 100, format: .percent)) {
                Slider(value: $limited, in: 50...200, enabledBounds: 50...150,
                       label: { Text(context.text("Speed")) },
                       ticks: { SliderTick(context.text("Normal"), 100.0) })
                    .accessibilityValue(Text(limited / 100, format: .percent))
                    .accessibilityIdentifier(context.id("speed-limited"))
            }
        default:
            row(context.text("Fan"), value: Text(fan / 100, format: .percent)) {
                Slider(value: $fan, in: 0...100) {
                    Text(context.text("Fan"))
                }
                .accessibilityValue(Text(fan / 100, format: .percent))
                .accessibilityIdentifier(context.id("fan"))
            }
        }
    }

    private var footer: String {
        switch context.variant {
        case "value-labels": context.text("Slower prints look better; faster ones finish sooner.")
        case "ticks": context.text("The knob snaps to Off, Half and Full.")
        case "neutral": context.text("100 % is the filament's own flow. Changes apply to the print that's running now.")
        case "stepped": context.text("Layer heights move in steps a 0.4 mm nozzle prints well.")
        case "limited": context.text("This printer tops out at 150 %, so the rest of the scale is shown but can't be picked.")
        default: context.text("Cools each layer as it's printed. Changes apply at once.")
        }
    }

    /// The label with the value trailing above the slider, the way a slider row reads in a Form.
    private func row(_ label: String, value: Text, @ViewBuilder slider: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
            if context.flag("value") {
                LabeledContent {
                    value.monospacedDigit()
                } label: {
                    Text(label)
                }
                .accessibilityHidden(true)
            } else {
                Text(label).accessibilityHidden(true)
            }
            slider()
        }
    }
}
