// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension FormsAndInputEntries {
    static let steppers = GalleryEntry(
        id: "native.steppers", name: "Steppers",
        summary: "Nudges a number up or down by a fixed step: copies, degrees, a Z offset.",
        group: .formsAndInput, layer: .native,
        variants: [
            Variant("plain", "Plain"),
            Variant("unit", "With a value and unit"),
            Variant("field", "With a number field"),
        ],
        states: [.full, .disabled],
        controls: [.textLength, .count("step", "Temperature step", 1...25, initial: 5),
                   .toggle("footer", "Explain it", true)],
        rules: [35, 43],
        builtFrom: ["Stepper", "Stepper(value:in:step:format:)", "LabeledContent", "TextField(value:format:)",
                    ".labelsHidden()"],
        usedIn: ["Plate (copies)", "Printer controls", "Edit Filament"],
        whenToUse: """
            Small, exact changes to a number people can see: copies on the plate, a temperature in steps of \
            five, a Z offset in hundredths. Show the value and its unit in the row. Pair it with a number field \
            when the value might jump far, so typing and nudging both work in one row.
            """,
        whenNotToUse: """
            Large ranges people cross in one go (a slider or a field), values without a natural step, or \
            choosing between named options (a picker).
            """,
        motion: """
            The pressed half highlights and the value changes in place with tabular digits, so the row doesn't \
            shift. Holding a half repeats, faster the longer it's held. Nothing moves, so Reduce Motion changes \
            nothing.
            """,
        snippet: """
            Stepper(value: $nozzle, in: 0...300, step: 5, format: .number) {
                LabeledContent("Nozzle", value: "\\(Int(nozzle)) °C")
            }
            """,
        stage: .fill(minHeight: 240)
    ) { context in
        SteppersStage(context: context)
    }
}

private struct SteppersStage: View {
    let context: EntryContext
    @State private var copies = 3
    @State private var nozzle = 215.0
    @State private var zOffset = -0.12
    @State private var bed: Double? = 60
    private var bedStep: Double { Double(context.count("step")) }

    var body: some View {
        Form {
            Section {
                switch context.variant {
                case "unit": unit
                case "field": field
                default: plain
                }
            } header: {
                Text(context.variant == "plain" ? context.text("Benchy") : context.text("Ember Orange"))
            } footer: {
                if context.flag("footer") { Text(footer) }
            }
        }
        .formsStageHeight(context.variant == "unit" ? 240 : 200)
        .disabled(context.state == .disabled)
    }

    private var plain: some View {
        Stepper(value: $copies, in: 1...20) {
            LabeledContent(context.text("Copies")) {
                Text(copies, format: .number).monospacedDigit()
            }
        }
        .accessibilityValue(Text(copies, format: .number))
        .accessibilityIdentifier(context.id("copies"))
    }

    @ViewBuilder private var unit: some View {
        Stepper(value: $nozzle, in: 0...300, step: Double(context.count("step")), format: .number) {
            LabeledContent(context.text("Nozzle")) {
                Text("\(Int(nozzle)) °C").monospacedDigit()
            }
        }
        .accessibilityValue(Text(Measurement(value: nozzle, unit: UnitTemperature.celsius), format: .measurement(width: .wide)))
        .accessibilityIdentifier(context.id("nozzle"))
        Stepper(value: $zOffset, in: -2...2, step: 0.01, format: .number.precision(.fractionLength(2))) {
            LabeledContent(context.text("Z offset")) {
                Text("\(zOffset, format: .number.precision(.fractionLength(2))) mm").monospacedDigit()
            }
        }
        .accessibilityValue(Text("\(zOffset, format: .number.precision(.fractionLength(2))) millimeters"))
        .accessibilityIdentifier(context.id("z-offset"))
    }

    private var field: some View {
        LabeledContent(context.text("Bed")) {
            HStack(spacing: Tokens.Spacing.s) {
                TextField(context.text("Bed"), value: $bed, format: .number, prompt: Text(verbatim: "60"))
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
                    .monospacedDigit()
                    .fixedSize()
                    .accessibilityIdentifier(context.id("bed-field"))
                Text(verbatim: "°C")
                    .accessibilityHidden(true)
                Stepper(context.text("Bed")) {
                    bed = min((bed ?? 0) + bedStep, 120)
                } onDecrement: {
                    bed = max((bed ?? 0) - bedStep, 0)
                }
                    .labelsHidden()
                    .accessibilityValue(Text("\(Int(bed ?? 0)) °C"))
                    .accessibilityIdentifier(context.id("bed-stepper"))
            }
        }
    }

    private var footer: String {
        switch context.variant {
        case "unit": context.text("Degrees move in the step you set; the Z offset moves in hundredths of a millimeter.")
        case "field": context.text("Type a temperature, or nudge it with the stepper.")
        default: context.text("Copies are spread across the plate when you slice.")
        }
    }
}
