// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import Sampo3DGeometry
import SwiftUI

/// One setting of a generator's form, with the control its kind takes, then the core's findings
/// about it, each a row of its own under it. Lengths show in the person's unit and are kept in
/// millimeters.
struct GeneratorFieldRowView: View {
    @Bindable var model: GeneratorEditorModel
    let field: GeneratorField
    @Environment(\.displayUnits) private var units
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        control
            .accessibilityHint(Text(verbatim: field.summary ?? ""))
            .accessibilityIdentifier("create.generator.field.\(field.id.replacingOccurrences(of: "_", with: "-"))")
        ForEach(model.findings(for: field), id: \.self) { finding in
            GeneratorFindingRowView(finding: finding, field: field)
        }
    }

    @ViewBuilder private var control: some View {
        switch field.kind {
        case .text:
            LabeledContent {
                TextField(text: $model[string: field],
                          prompt: Text(verbatim: field.defaultValue?.string ?? "")) {
                    Text(verbatim: field.title)
                }
                .multilineTextAlignment(.trailing)
                .submitLabel(.done)
            } label: {
                Text(verbatim: field.title)
            }
        case .number(let minimum, let maximum, let step, let unit, let whole):
            let shown = Shown(unit: unit, whole: whole, step: step, lengthUnit: units.lengthUnit)
            if let minimum, let maximum {
                let range = (minimum / shown.millimetersPerUnit)...(maximum / shown.millimetersPerUnit)
                if typeSize.isAccessibilitySize {
                    stackedNumber(shown, in: range)
                } else {
                    NumberEntry(Text(verbatim: field.title), value: $model[number: field, millimetersPerUnit: shown.millimetersPerUnit],
                                in: range, step: shown.step, unit: shown.symbol, fractionDigits: shown.fractionDigits)
                }
            } else {
                LabeledContent {
                    TextField(value: $model[number: field, millimetersPerUnit: shown.millimetersPerUnit], format: .number) {
                        Text(verbatim: field.title)
                    }
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                } label: {
                    Text(verbatim: field.title)
                }
            }
        case .choice(let options):
            let picker = Picker(selection: $model[string: field]) {
                ForEach(options) { option in
                    Text(verbatim: option.title).tag(option.value)
                }
            } label: {
                Text(verbatim: field.title)
            }
            // A menu's label stays on one line and cuts a long choice short at the accessibility
            // sizes; a page of its own wraps it, as the font setting does.
            if typeSize.isAccessibilitySize {
                picker.pickerStyle(.navigationLink)
            } else {
                picker
            }
        case .font:
            GeneratorFontPickerView(title: field.title, selection: $model[string: field])
        case .toggle:
            Toggle(isOn: $model[bool: field]) {
                Text(verbatim: field.title)
            }
        }
    }

    /// A bounded number at the accessibility text sizes: the title, then a field that takes the
    /// row's width, then the stepper under it. The kit's `NumberEntry` keeps its field at its
    /// ideal width, which a long title widens past a phone's width at these sizes, and puts the
    /// stepper beside it. The model keeps the value within bounds and on its step.
    private func stackedNumber(_ shown: Shown, in range: ClosedRange<Double>) -> some View {
        let value = $model[number: field, millimetersPerUnit: shown.millimetersPerUnit]
        let number = value.wrappedValue.formatted(.number.precision(.fractionLength(shown.fractionDigits)))
        return VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            Text(verbatim: field.title)
                .accessibilityHidden(true)
            HStack(spacing: Tokens.Spacing.xxs) {
                TextField(value: value, format: .number.precision(.fractionLength(shown.fractionDigits))) {
                    Text(verbatim: field.title)
                }
                .keyboardType(shown.fractionDigits > 0 ? .decimalPad : .numberPad)
                if let symbol = shown.symbol {
                    Text(verbatim: symbol).foregroundStyle(.secondary).accessibilityHidden(true)
                }
            }
            .font(.forge(Tokens.Typography.numeric))
            .padding(.horizontal, Tokens.Spacing.s)
            .frame(minHeight: Tokens.Size.hitTarget)
            .background(.fill.tertiary, in: .rect(cornerRadius: Tokens.Radius.m))
            Stepper(value: value, in: range, step: shown.step) {
                Text(verbatim: field.title)
            }
            .labelsHidden()
            .accessibilityValue(Text(verbatim: shown.symbol.map { "\(number) \($0)" } ?? number))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// How a number shows: lengths in the person's unit, the rest as the manifest keeps them.
    struct Shown {
        let unit: GeneratorField.Unit
        let whole: Bool
        /// The manifest's step (`multipleOf`), in its own unit.
        let manifestStep: Double?
        let lengthUnit: UnitLength

        init(unit: GeneratorField.Unit, whole: Bool, step: Double?, lengthUnit: UnitLength) {
            self.unit = unit
            self.whole = whole
            manifestStep = step
            self.lengthUnit = lengthUnit
        }

        private var inches: Bool { unit == .millimeters && lengthUnit == .inches }
        private var ownStep: Double { manifestStep ?? (whole ? 1 : 0.5) }

        /// 25.4 for a length shown in inches, else 1.
        var millimetersPerUnit: Double { inches ? 25.4 : 1 }

        var symbol: String? {
            switch unit {
            case .millimeters: lengthUnit.symbol
            case .degrees: "°"
            case .percent: "%"
            case .none: nil
            }
        }

        /// The stepper's step, in the shown unit: the manifest's, or a twentieth of an inch.
        var step: Double { inches ? max(0.05, ownStep / millimetersPerUnit) : ownStep }

        var fractionDigits: Int {
            if whole { return 0 }
            if inches { return 2 }
            return ownStep < 1 ? 1 : 0
        }
    }
}
