// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import ProjectFormat
import SwiftUI

/// Which field on the typing page has the keyboard.
enum TypingField: Hashable {
    case description
    case value(String)
}

extension CaptureSession {
    /// The sizes' rows: the dimensions, then the prompts still wanted.
    var sizeRows: [TypedDimensionRow.Row] {
        record.dimensions.map { .dimension($0) } + promptsWithoutRows.map { .wanted($0) }
    }
}

/// A dimension that matters, typed in place: its name, its value in millimeters, and where
/// the value came from. An AI value waiting for review has keep (✓) and clear (✕).
struct TypedDimensionRow: View {
    enum Row: Identifiable {
        case dimension(PartDimension)
        case wanted(DimensionPrompt)

        var isWanted: Bool { if case .wanted = self { true } else { false } }

        /// A wanted size keeps its row, and the keyboard, once it has a reading.
        var id: String {
            switch self {
            case .dimension(let dimension): dimension.prompt.map { "prompt-\($0)" } ?? dimension.id.uuidString
            case .wanted(let prompt): "prompt-\(prompt.id)"
            }
        }
    }

    @Bindable var session: CaptureSession
    let row: Row
    var focus: FocusState<TypingField?>.Binding
    @State private var text = ""
    /// What the field showed before typing: leaving it unchanged adds nothing.
    @State private var shown = ""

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

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) {
                    Text(label)
                    Spacer(minLength: 8)
                    valueField
                    reviewButtons
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text(label)
                    HStack { valueField; reviewButtons }
                }
            }
            if let best { SourceBadge(reading: best) }
        }
        .padding(.horizontal)
        .padding(.vertical, 10)
        .onAppear(perform: showBest)
        .onChange(of: best?.valueMM) { _, _ in
            if focus.wrappedValue != .value(row.id) { showBest() }
        }
        .onChange(of: focus.wrappedValue) { old, new in
            if old == .value(row.id), new != .value(row.id) { commit() }
        }
    }

    private var valueField: some View {
        HStack(spacing: 4) {
            TextField("—", text: $text)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
                .focused(focus, equals: .value(row.id))
                .onSubmit(commit)
                .frame(minWidth: 56, maxWidth: 88)
            Text("mm").foregroundStyle(.secondary).accessibilityHidden(true)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Color(uiColor: .tertiarySystemFill), in: .rect(cornerRadius: 8))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("\(label), millimeters"))
    }

    @ViewBuilder private var reviewButtons: some View {
        if let review, case .dimension(let dimension) = row {
            Button("Keep", systemImage: "checkmark") { session.keepAIValue(review.id) }
                .labelStyle(.iconOnly)
                .actionButton(.secondary)
                .buttonBorderShape(.circle)
                .accessibilityLabel(Text("Keep \(label)"))
            Button("Clear", systemImage: "xmark") { session.clearAIValue(review.id, from: dimension.id) }
                .labelStyle(.iconOnly)
                .actionButton(.secondary)
                .buttonBorderShape(.circle)
                .accessibilityLabel(Text("Clear \(label)"))
        }
    }

    private func showBest() {
        text = best.map { $0.valueMM.formatted(.number.precision(.fractionLength(1))) } ?? ""
        shown = text
    }

    /// A typed number becomes the person's own reading, which outranks every other source.
    private func commit() {
        guard text != shown else { return }
        guard let value = MillimeterField.parse(text) else {
            showBest()
            return
        }
        switch row {
        case .dimension(let dimension):
            session.addTyped(value, label: dimension.label, prompt: dimension.prompt.flatMap(DimensionPrompt.with(id:)))
        case .wanted(let prompt):
            session.addTyped(value, label: prompt.label, prompt: prompt)
        }
    }
}

/// The small AI mark beside anything AI does.
struct AIMark: View {
    var body: some View {
        Text("AI")
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 5)
            .padding(.vertical, 1)
            .overlay(Capsule().stroke(.purple))
            .foregroundStyle(.purple)
            .accessibilityLabel("uses AI")
    }
}
