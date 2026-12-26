// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import ProjectFormat
import SwiftUI

/// A dimension that matters, typed in place: its name with where its value came from, and the
/// value in the person's length unit (models stay in millimeters inside), "—" when empty. A
/// typed number becomes the person's own reading, which outranks every other source. An AI
/// value waiting for review has Keep and Clear.
struct DimensionEntryRowView: View {
    @Bindable var session: CaptureSession
    let row: TypedDimensionRow.Row
    var focus: FocusState<TypingField?>.Binding
    /// The value as shown, in the person's unit; nil when empty.
    @State private var value: Double?
    @Environment(\.displayUnits) private var units

    private var label: String {
        switch row {
        case .dimension(let dimension): dimension.label
        case .wanted(let prompt): prompt.label
        }
    }

    private var best: DimensionReading? {
        if case .dimension(let dimension) = row { return dimension.best }
        return nil
    }

    private var review: DimensionReading? {
        if case .dimension(let dimension) = row { return session.readingToReview(in: dimension.id) }
        return nil
    }

    private var unit: UnitLength { units.lengthUnit }

    var body: some View {
        LabeledContent {
            HStack(spacing: Tokens.Spacing.s) {
                TextField(value: $value, format: .number.precision(.fractionLength(0...(unit == .inches ? 3 : 1))),
                          prompt: Text(verbatim: "—")) {
                    Text(verbatim: label)
                }
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
                .focused(focus, equals: .value(row.id))
                .onSubmit { commit(value) }
                .frame(minWidth: 56, maxWidth: 96)
                .accessibilityLabel(Text("\(label), \(unitName)", tableName: "Create", comment: "Typing page: a size's field, with its unit"))
                Text(verbatim: unit.symbol).foregroundStyle(.secondary).accessibilityHidden(true)
                reviewButtons
            }
        } label: {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(verbatim: label)
                if let best { SourceBadge(reading: best) }
            }
        }
        .labeledContentStyle(SizeRowStyle())
        .onAppear(perform: showBest)
        .onChange(of: best?.valueMM) { _, _ in
            if focus.wrappedValue != .value(row.id) { showBest() }
        }
        .onChange(of: unit) { _, _ in showBest() }
        // The field may hand over its value just after its focus goes: either commits it.
        .onChange(of: value) { _, new in
            if focus.wrappedValue != .value(row.id) { commit(new) }
        }
        .onChange(of: focus.wrappedValue) { old, new in
            if old == .value(row.id), new != .value(row.id) { commit(value) }
        }
    }

    @ViewBuilder private var reviewButtons: some View {
        if let review, case .dimension(let dimension) = row {
            Button { session.keepAIValue(review.id) } label: {
                Label { Text("Keep", tableName: "Create", comment: "Typing page: keeps AI's value") } icon: { Image(systemName: "checkmark") }
            }
            .labelStyle(.iconOnly)
            .actionButton(.secondary)
            .buttonBorderShape(.circle)
            .accessibilityLabel(Text("Keep \(label)", tableName: "Create", comment: "Typing page: keeps AI's value for a size"))
            Button { session.clearAIValue(review.id, from: dimension.id) } label: {
                Label { Text("Clear", tableName: "Create", comment: "Typing page: clears AI's value") } icon: { Image(systemName: "xmark") }
            }
            .labelStyle(.iconOnly)
            .actionButton(.secondary)
            .buttonBorderShape(.circle)
            .accessibilityLabel(Text("Clear \(label)", tableName: "Create", comment: "Typing page: clears AI's value for a size"))
        }
    }

    private var unitName: String {
        unit == .inches
            ? String(localized: "inches", table: "Create", comment: "Typing page: the unit, spoken")
            : String(localized: "millimeters", table: "Create", comment: "Typing page: the unit, spoken")
    }

    private func shown(_ millimeters: Double) -> Double {
        Measurement(value: millimeters, unit: UnitLength.millimeters).converted(to: unit).value
    }

    private func millimeters(_ shown: Double) -> Double {
        Measurement(value: shown, unit: unit).converted(to: .millimeters).value
    }

    private func showBest() {
        value = best.map { shown($0.valueMM) }
    }

    /// A changed, positive number joins the dimension as typed; anything else puts back what
    /// was there.
    private func commit(_ new: Double?) {
        let current = best.map { shown($0.valueMM) }
        guard let new else {
            if current != nil { showBest() }
            return
        }
        guard new != current else { return }
        guard new > 0, new.isFinite else {
            showBest()
            return
        }
        let mm = millimeters(new)
        // Within the shown precision of what's there: the field only rounded it.
        if let best, abs(best.valueMM - mm) < (unit == .inches ? 0.0254 : 0.05) { return }
        switch row {
        case .dimension(let dimension):
            session.addTyped(mm, label: dimension.label, prompt: dimension.prompt.flatMap(DimensionPrompt.with(id:)))
        case .wanted(let prompt):
            session.addTyped(mm, label: prompt.label, prompt: prompt)
        }
    }
}

/// The value keeps its place at the row's end and the name wraps beside it; the system's style
/// drops the value under a name too long for one line. Stacked at the accessibility text sizes.
private struct SizeRowStyle: LabeledContentStyle {
    @Environment(\.dynamicTypeSize) private var typeSize

    func makeBody(configuration: Configuration) -> some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Tokens.Spacing.s))
            : AnyLayout(HStackLayout(spacing: Tokens.Spacing.m))
        layout {
            configuration.label.frame(maxWidth: .infinity, alignment: .leading)
            configuration.content.layoutPriority(1)
        }
    }
}
