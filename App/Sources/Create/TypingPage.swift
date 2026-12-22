// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import ProjectFormat
import SwiftUI

/// Create without the camera (forge D-45 update, round 3 Flow 4): a plain page that follows
/// the system appearance, where "What do you want to make?" comes first, then the dimensions
/// that matter, each typed in place with where its number came from, *Suggest values* when
/// AI is on, and Make It and Save. Create opens here until the camera has been used, so no
/// camera permission is asked before someone chooses it (D-36). Two columns on wide windows.
struct TypingPage: View {
    @Bindable var session: CaptureSession
    let isSaving: Bool
    var isMaking = false
    /// Asks AI for values; `nil` when AI is off or not ready.
    let onSuggest: (() -> Void)?
    /// Builds the part (and saves it) or Scan's model; `nil` when there's nothing to build from.
    let onMakeIt: (() -> Void)?
    let onSave: () -> Void
    let onCamera: () -> Void

    @Environment(\.workspaceLayout) private var layout
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.displayUnits) private var units
    @FocusState private var focus: TypingField?

    private var twoColumns: Bool { horizontalSizeClass == .regular && layout != .compact }

    var body: some View {
        ScrollView {
            Group {
                if twoColumns {
                    HStack(alignment: .top, spacing: 32) {
                        describe.frame(maxWidth: .infinity, alignment: .topLeading)
                        dimensionsAndActions.frame(maxWidth: .infinity, alignment: .topLeading)
                    }
                    .frame(maxWidth: 1000)
                } else {
                    VStack(alignment: .leading, spacing: 24) {
                        describe
                        dimensionsAndActions
                    }
                    .frame(maxWidth: 640)
                }
            }
            .padding()
            .frame(maxWidth: .infinity)
            // The number pad has no Return key: a tap anywhere else on the page puts it away.
            .contentShape(.rect)
            .onTapGesture { focus = nil }
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Color(uiColor: .systemGroupedBackground))
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { focus = nil }
            }
        }
    }

    // MARK: What do you want to make?

    private var describe: some View {
        VStack(alignment: .leading, spacing: 14) {
            TextField("Description", text: $session.description,
                      prompt: Text(session.goal == .scan ? "What are you scanning?" : "What do you want to make?"), axis: .vertical)
                .lineLimit(3...8)
                .font(.title3.weight(.semibold))
                .focused($focus, equals: .description)
                .padding()
                .frame(minHeight: 110, alignment: .topLeading)
                .background(Color(uiColor: .secondarySystemGroupedBackground), in: .rect(cornerRadius: 16))
                .accessibilityLabel("What do you want to make?")
            if session.description.isEmpty {
                StarterChips { starter in
                    session.description = starter.text
                    focus = .description
                }
            }
            Button(action: onCamera) {
                Label(session.description.isEmpty ? LocalizedStringKey("Or point the camera at the part to measure it") : "Measure it with the camera",
                      systemImage: "camera")
                    .font(.subheadline)
            }
            .accessibilityHint("Switches to the camera, keeping what you typed")
        }
    }

    // MARK: Dimensions that matter

    @ViewBuilder private var dimensionsAndActions: some View {
        VStack(alignment: .leading, spacing: 16) {
            if session.goal == .part, showsDimensions { shapePicker }
            if showsDimensions {
                Text("Dimensions that matter")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                VStack(spacing: 0) {
                    ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                        if index > 0 { Divider().padding(.leading) }
                        TypedDimensionRow(session: session, row: row, focus: $focus)
                    }
                }
                .background(Color(uiColor: .secondarySystemGroupedBackground), in: .rect(cornerRadius: 16))
                suggestions
            }
            if !session.record.photos.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Photos").font(.headline).accessibilityAddTraits(.isHeader)
                    PhotoGrid(urls: session.photoURLs)
                }
            }
            actions
        }
    }

    /// The dimensions appear once there's something to fit them to.
    private var showsDimensions: Bool {
        !session.description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !session.record.dimensions.isEmpty
            || session.partShape != nil
    }

    // MARK: What it's made as

    /// The part Make It builds: picked from the description's words until the person chooses.
    private var shapePicker: some View {
        let chosen = Binding<PartShape?>(get: { session.partShape ?? PartShape.matching(session.description) },
                                         set: { session.partShape = $0 })
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Make it as").font(.headline).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                Picker("Make it as", selection: chosen) {
                    if chosen.wrappedValue == nil { Text("Choose…").tag(PartShape?.none) }
                    ForEach(PartShape.allCases) { shape in
                        Label(shape.title, systemImage: shape.symbol).tag(PartShape?.some(shape))
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
            }
            Text(chosen.wrappedValue?.summary
                 ?? String(localized: "Thingforge can make these on this device so far; hooks, brackets, clips and knobs come later."))
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    /// The capture's dimensions, then those still wanted.
    private var rows: [TypedDimensionRow.Row] {
        session.record.dimensions.map { .dimension($0) } + session.promptsWithoutRows.map { .wanted($0) }
    }

    @ViewBuilder private var suggestions: some View {
        let reviewing = !session.aiValuesToReview.isEmpty
        if reviewing {
            Text("Keep or clear each suggested value; typed values always win.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        if session.tier != .none {
            HStack(spacing: 12) {
                if let onSuggest {
                    Button(action: onSuggest) {
                        HStack(spacing: 6) {
                            Label("Suggest values", systemImage: "sparkles")
                            AIMark()
                        }
                    }
                    .actionButton(.secondary)
                    .accessibilityHint("AI proposes values; you keep or clear each one")
                }
                Spacer(minLength: 0)
                AIAssistanceMenu(assistance: $session.aiAssistance, tier: session.tier)
            }
        }
    }

    // MARK: Make It, Save for Later

    /// Make It leads: it builds the part, saves it in Library and opens it on the plate. *Save
    /// for Later* keeps a capture with no model yet (forge-ios#227).
    private var actions: some View {
        VStack(spacing: 8) {
            Button {
                onMakeIt?()
            } label: {
                if isMaking {
                    HStack(spacing: 8) { ProgressView().tint(.white); Text("Making…") }
                } else {
                    Label("Make It", systemImage: "hammer")
                }
            }
            .actionButton(.primary, fillsWidth: true)
            .disabled(!canMake || isMaking || isSaving)
            .accessibilityHint("Builds it, saves it in Library and opens it on the plate")
            if let blocker, !session.isEmpty || !session.description.isEmpty {
                Text(blocker)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Button {
                onSave()
            } label: {
                if isSaving { ProgressView() } else { Text("Save for Later") }
            }
            .disabled(session.isEmpty || isSaving || isMaking)
            .accessibilityHint("Keeps what you have in Library as a new project, without a model")
        }
    }

    private var canMake: Bool {
        guard onMakeIt != nil else { return false }
        return session.goal == .scan || session.partPlan.isReady
    }

    /// Why Make It can't go yet.
    private var blocker: String? {
        switch session.goal {
        case .scan: onMakeIt == nil ? String(localized: "Make It builds a model once there are 20 photos or a walk-around.") : nil
        case .part: session.partPlan.blocker(units: units)
        }
    }
}

/// Which field on the typing page has the keyboard.
enum TypingField: Hashable {
    case description
    case value(String)
}

/// A dimension that matters, typed in place: its name, its value in millimeters, and where
/// the value came from. An AI value waiting for review has keep (✓) and clear (✕).
struct TypedDimensionRow: View {
    enum Row: Identifiable {
        case dimension(PartDimension)
        case wanted(DimensionPrompt)

        var id: String {
            switch self {
            case .dimension(let dimension): dimension.id.uuidString
            case .wanted(let prompt): "wanted-\(prompt.id)"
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
