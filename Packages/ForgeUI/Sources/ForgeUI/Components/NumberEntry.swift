// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// A number you can type or step: a `LabeledContent` with the title as its label, and a field
/// with the unit and iOS's `Stepper` as its content, so it lines up with a form's other rows.
/// Values are kept inside the range and rounded to the shown precision; holding the stepper
/// repeats, and it stops at the range's ends. At accessibility text sizes the title goes above
/// the controls. VoiceOver adjusts the stepper with swipes up and down and reads the unit.
/// Spec: forge `design/components/number-entry.md`.
public struct NumberEntry: View {
    @Binding private var value: Double
    private let title: Text
    private let range: ClosedRange<Double>
    private let step: Double
    private let unit: String?
    private let fractionDigits: Int
    @Environment(\.dynamicTypeSize) private var typeSize

    /// - Parameters:
    ///   - unit: A unit symbol after the field ("°C", "mm", "%").
    ///   - fractionDigits: Digits after the decimal point, shown and kept.
    public init(_ title: Text, value: Binding<Double>, in range: ClosedRange<Double>, step: Double = 1,
                unit: String? = nil, fractionDigits: Int = 0) {
        self._value = value
        self.title = title
        self.range = range
        self.step = step
        self.unit = unit
        self.fractionDigits = fractionDigits
    }

    public var body: some View {
        let entry = LabeledContent {
            HStack(spacing: Tokens.Spacing.s) {
                field
                Stepper(value: kept, in: range, step: step) { title }
                    .labelsHidden()
                    .accessibilityValue(Text(verbatim: spokenValue))
            }
        } label: {
            title
        }
        if typeSize.isAccessibilitySize {
            entry.labeledContentStyle(StackedLabeledContentStyle())
        } else {
            entry
        }
    }

    /// The value, clamped and rounded whichever control sets it.
    private var kept: Binding<Double> {
        Binding(get: { value }, set: { value = Self.clamped($0, to: range, fractionDigits: fractionDigits) })
    }

    private var field: some View {
        HStack(spacing: Tokens.Spacing.xxs) {
            TextField(value: kept, format: .number.precision(.fractionLength(fractionDigits))) { title }
                .multilineTextAlignment(.trailing)
                .foregroundStyle(.primary)
                .frame(minWidth: Tokens.Size.hitTarget)
                .fixedSize()
                #if os(iOS)
                .keyboardType(fractionDigits > 0 ? .decimalPad : .numberPad)
                #endif
            if let unit { Text(verbatim: unit).foregroundStyle(.secondary).fixedSize() }
        }
        .font(.forge(Tokens.Typography.numeric))
        .padding(.horizontal, Tokens.Spacing.s)
        .frame(minHeight: Tokens.Size.hitTarget)
        .background(.fill.tertiary, in: .rect(cornerRadius: Tokens.Radius.m))
    }

    private var spokenValue: String {
        let number = value.formatted(.number.precision(.fractionLength(fractionDigits)))
        return unit.map { "\(number) \($0)" } ?? number
    }

    /// The value inside the range, rounded to the digits shown.
    nonisolated static func clamped(_ value: Double, to range: ClosedRange<Double>, fractionDigits: Int) -> Double {
        guard value.isFinite else { return range.lowerBound }
        let scale = (0..<max(fractionDigits, 0)).reduce(1.0) { result, _ in result * 10 }
        let rounded = (value * scale).rounded() / scale
        return min(max(rounded, range.lowerBound), range.upperBound)
    }
}

/// The title above the controls, for accessibility text sizes, where a row has no room for both.
private struct StackedLabeledContentStyle: LabeledContentStyle {
    @Environment(\.cardRowInset) private var inset
    @Environment(\.cardRowPadding) private var padding

    func makeBody(configuration: Configuration) -> some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            configuration.label
            configuration.content
        }
        .padding(.horizontal, inset ?? 0)
        .padding(.vertical, padding)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#if DEBUG
private struct NumberEntryGallery: View {
    @State private var nozzle = 210.0
    @State private var layerHeight = 0.2
    @State private var infill = 15.0

    var body: some View {
        PreviewGallery {
            PreviewCell(title: "Temperature, layer height, percentage") {
                VStack(spacing: Tokens.Spacing.s) {
                    NumberEntry(Text(verbatim: "Nozzle"), value: $nozzle, in: 0...300, step: 5, unit: "°C")
                    NumberEntry(Text(verbatim: "Layer height"), value: $layerHeight, in: 0.04...0.32, step: 0.04,
                                unit: "mm", fractionDigits: 2)
                    NumberEntry(Text(verbatim: "Infill"), value: $infill, in: 0...100, step: 5, unit: "%")
                }
            }
            PreviewCell(title: "At the limit") {
                NumberEntry(Text(verbatim: "Bed"), value: .constant(120), in: 0...120, step: 5, unit: "°C")
            }
        }
    }
}

#Preview("Compact", traits: .fixedLayout(width: 393, height: 852)) { NumberEntryGallery() }
#Preview("Compact height", traits: .fixedLayout(width: 852, height: 393)) { NumberEntryGallery() }
#Preview("Medium", traits: .fixedLayout(width: 744, height: 1133)) { NumberEntryGallery() }
#Preview("Expanded", traits: .fixedLayout(width: 1180, height: 820)) { NumberEntryGallery() }
#Preview("Large", traits: .fixedLayout(width: 1366, height: 1024)) { NumberEntryGallery() }
#Preview("Large text", traits: .fixedLayout(width: 393, height: 852)) {
    NumberEntryGallery().environment(\.dynamicTypeSize, .accessibility3)
}
#endif
