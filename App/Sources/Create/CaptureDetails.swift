// SPDX-License-Identifier: AGPL-3.0-only
import CaptureKit
import ProjectFormat
import SwiftUI
import UIKit

/// The capture's panel on the camera page, titled with the description: the description
/// first, then the goal's section (`leading`), every dimension with where its number came
/// from and how sure it is (forge D-45), the dimensions still wanted, photos, and the AI
/// level (`trailing`). It closes with Done; Save is on the camera page, once.
struct CaptureDetails<Leading: View, Trailing: View>: View {
    @Bindable var session: CaptureSession
    /// Shown as the inspector column rather than a sheet.
    var inColumn = false
    let onDone: () -> Void
    @ViewBuilder var leading: Leading
    @ViewBuilder var trailing: Trailing
    @FocusState private var describing: Bool

    var body: some View {
        NavigationStack {
            List {
                columnHeader
                Section("Description") {
                    TextField("What is it, and what does it fit?", text: $session.description, axis: .vertical)
                        .lineLimit(2...6)
                        .focused($describing)
                        .accessibilityLabel("Description")
                    if session.description.isEmpty {
                        StarterChips { starter in
                            session.description = starter.text
                            describing = true
                        }
                    }
                }

                // The goal's controls come after the description, so the rows they add as
                // the description grows never push the field away while typing (forge-ios#122).
                leading

                Section {
                    if session.record.dimensions.isEmpty {
                        Text("No measurements yet. Measure with the camera, or type what your calipers say.")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(session.record.dimensions) { dimension in
                        DimensionRow(dimension: dimension)
                    }
                    .onDelete { session.removeDimensions(at: $0) }
                } header: {
                    Text("Dimensions")
                } footer: {
                    Text("Each number shows where it came from. Your own measurements take priority over the camera’s.")
                }

                Section("Still wanted") {
                    ForEach(session.prompts) { prompt in
                        WantedRow(label: prompt.label) { session.addTyped($0, label: prompt.label, prompt: prompt) }
                    }
                    OtherMeasurementRow { label, value in session.addTyped(value, label: label) }
                }

                Section("Photos") {
                    if session.record.photos.isEmpty && session.record.objectCaptureImages == nil {
                        Text("No photos yet.").foregroundStyle(.secondary)
                    }
                    if !session.record.photos.isEmpty {
                        PhotoGrid(urls: session.photoURLs)
                    }
                    if session.record.objectCaptureImages != nil {
                        Label("Object Capture images saved", systemImage: "rotate.3d")
                    }
                }

                trailing
            }
            .navigationTitle(PanelTitle.text(for: session.description))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if !inColumn {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done", action: onDone)
                    }
                }
            }
        }
    }

    /// In the inspector column the title and Done are a row of the list: an inspector's
    /// toolbar joins the page's navigation bar, which the camera page hides.
    @ViewBuilder private var columnHeader: some View {
        if inColumn {
            HStack(alignment: .firstTextBaseline) {
                Text(PanelTitle.text(for: session.description))
                    .font(.headline)
                    .lineLimit(2)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                Button("Done", action: onDone)
                    .buttonStyle(.glass)
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 8, leading: 4, bottom: 0, trailing: 4))
        }
    }
}

/// The panel's title: the description, or "New Part" before there is one.
enum PanelTitle {
    static func text(for description: String) -> String {
        let trimmed = description.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? String(localized: "New Part") : trimmed
    }
}

/// Ways to start a description ("Hook", "Box with a lid"), wrapping rather than cutting off.
struct StarterChips: View {
    let onPick: (DescriptionStarter) -> Void

    var body: some View {
        WrappingHStack(spacing: 8) {
            ForEach(DescriptionStarter.allCases, id: \.self) { starter in
                Button(starter.title) { onPick(starter) }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Ways to start")
    }
}

/// The capture's photos as thumbnails.
struct PhotoGrid: View {
    let urls: [URL]

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 72), spacing: 6)], spacing: 6) {
            ForEach(urls, id: \.self) { Thumbnail(url: $0) }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("^[\(urls.count) photo](inflect: true)"))
    }
}

/// A dimension, its best value, and the badge saying where it came from; earlier or weaker
/// readings underneath.
struct DimensionRow: View {
    let dimension: PartDimension

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(dimension.label)
                Spacer()
                if let best = dimension.best {
                    Text(ReadingText.value(best.valueMM)).monospacedDigit().fontWeight(.semibold)
                        .foregroundStyle(ReadingText.isTooUncertain(best) ? .secondary : .primary)
                } else {
                    Text("Wanted").foregroundStyle(.secondary)
                }
            }
            if let best = dimension.best {
                SourceBadge(reading: best)
                ForEach(dimension.readings.filter { $0.id != best.id }) { other in
                    Text("Also \(ReadingText.full(other))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// "measured", "LiDAR ±8 mm", "AI-inferred", with an icon and a colour for the confidence;
/// a reading too uncertain to use says so under it.
struct SourceBadge: View {
    let reading: DimensionReading

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            badge
            if ReadingText.isTooUncertain(reading) {
                Text("Too uncertain to use. Measure it with calipers or a ruler.")
                    .foregroundStyle(.orange)
            }
        }
        .font(.caption.weight(.medium))
    }

    private var badge: some View {
        HStack(spacing: 6) {
            Label(ReadingText.source(reading), systemImage: ReadingText.symbol(for: reading.source))
                .foregroundStyle(color)
            if reading.ai {
                Text("AI")
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .overlay(Capsule().stroke(.purple))
                    .foregroundStyle(.purple)
                    .accessibilityLabel(reading.aiProvider.map { Text("from AI, \($0)") } ?? Text("from AI"))
            }
        }
    }

    private var color: Color {
        if ReadingText.isTooUncertain(reading) { return .orange }
        return switch reading.confidence {
        case .measured: .green
        case .estimated: .blue
        case .inferred: .purple
        }
    }
}

/// A wanted dimension with a field to type it in, in millimeters.
private struct WantedRow: View {
    let label: String
    let onAdd: (Double) -> Void
    @State private var text = ""

    var body: some View {
        HStack {
            Text(label)
            Spacer()
            MillimeterField(text: $text) { onAdd($0); text = "" }
                .accessibilityLabel(Text("\(label), millimeters"))
        }
    }
}

/// Any other dimension: a name and a value.
private struct OtherMeasurementRow: View {
    let onAdd: (String, Double) -> Void
    @State private var label = ""
    @State private var text = ""

    var body: some View {
        HStack {
            TextField("Other", text: $label)
            MillimeterField(text: $text) { value in
                onAdd(label, value)
                label = ""
                text = ""
            }
            .accessibilityLabel(Text("Other measurement, millimeters"))
        }
    }
}

/// A short decimal field with "mm" after it; submits a positive number.
struct MillimeterField: View {
    @Binding var text: String
    let onSubmit: (Double) -> Void

    var body: some View {
        HStack(spacing: 4) {
            TextField("0.0", text: $text)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
                .frame(width: 72)
                .onSubmit(submit)
            Text("mm").foregroundStyle(.secondary).accessibilityHidden(true)
            Button("Add", systemImage: "plus.circle.fill", action: submit)
                .labelStyle(.iconOnly)
                .disabled(Self.parse(text) == nil)
        }
    }

    private func submit() {
        guard let value = Self.parse(text) else { return }
        onSubmit(value)
    }

    /// A positive number, with either a point or a comma as the decimal separator.
    static func parse(_ text: String) -> Double? {
        let value = Double(text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: "."))
        return value.flatMap { $0 > 0 && $0.isFinite ? $0 : nil }
    }
}

private struct Thumbnail: View {
    let url: URL
    @State private var image: UIImage?

    var body: some View {
        Rectangle()
            .fill(.quaternary)
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if let image { Image(uiImage: image).resizable().scaledToFill() }
            }
            .clipShape(.rect(cornerRadius: 8))
            .task(id: url) {
                let url = self.url
                image = await Task.detached { UIImage(contentsOfFile: url.path)?.preparingThumbnail(of: CGSize(width: 200, height: 200)) }.value
            }
    }
}

// MARK: - Entering a dimension

enum DimensionEntry: Identifiable, Hashable {
    /// Type a value, for `prompt` if given. `noLiDAR`: the person tried to measure on a device
    /// without LiDAR.
    case typed(DimensionPrompt?, noLiDAR: Bool = false)
    /// Name the pending LiDAR measurement.
    case naming

    var id: String {
        switch self {
        case .typed(let prompt, let noLiDAR): "typed-\(prompt?.id ?? "")-\(noLiDAR)"
        case .naming: "naming"
        }
    }
}

struct DimensionEntrySheet: View {
    let session: CaptureSession
    let entry: DimensionEntry
    @Environment(\.dismiss) private var dismiss
    @State private var label = ""
    @State private var prompt: DimensionPrompt?
    @State private var text = ""

    var body: some View {
        NavigationStack {
            Form {
                if case .naming = entry, let pending = session.pendingMeasurement {
                    let reading = DimensionReading(valueMM: pending.valueMM, source: .lidar, toleranceMM: pending.toleranceMM)
                    Section {
                        HStack(alignment: .firstTextBaseline) {
                            Text("Measured")
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text(ReadingText.value(reading.valueMM)).monospacedDigit().fontWeight(.semibold)
                                Text(ReadingText.source(reading))
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(ReadingText.isTooUncertain(reading) ? .orange : .blue)
                            }
                        }
                        .accessibilityElement(children: .combine)
                    } footer: {
                        if ReadingText.isTooUncertain(reading) {
                            Label {
                                Text("Too uncertain to use: the camera can be \(ReadingText.tolerance(pending.toleranceMM)) out either way on something \(ReadingText.value(pending.valueMM)) long. Measure it with calipers or a ruler and type the value below; the camera’s reading is kept, marked as uncertain.")
                            } icon: {
                                Image(systemName: "exclamationmark.triangle.fill")
                            }
                            .foregroundStyle(.orange)
                        } else {
                            Text("A number you type for the same dimension later takes priority.")
                        }
                    }
                }
                Section("What is it?") {
                    TextField("For example, hole diameter", text: $label)
                        .onChange(of: label) { _, new in if new != prompt?.label { prompt = nil } }
                    let choices = session.prompts
                    if !choices.isEmpty {
                        WrappingHStack(spacing: 8) {
                            ForEach(choices) { choice in
                                Button(choice.label) {
                                    prompt = choice
                                    label = choice.label
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                            }
                        }
                    }
                }
                if pendingIsTooUncertain {
                    Section("Your measurement") {
                        valueField
                    }
                }
                if case .typed(_, let noLiDAR) = entry {
                    Section {
                        valueField
                    } header: {
                        Text("Value")
                    } footer: {
                        Text(noLiDAR
                             ? "Measuring with the camera needs a device with LiDAR. Type what your calipers or ruler say."
                             : "Calipers or a ruler beat the camera: a typed value takes priority.")
                    }
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        if case .naming = entry { session.pendingMeasurement = nil }
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add", action: add).disabled(!canAdd)
                }
            }
            .onAppear {
                if case .typed(let given, _) = entry, let given {
                    prompt = given
                    label = given.label
                }
            }
        }
    }

    private var valueField: some View {
        HStack {
            TextField("Value", text: $text)
                .keyboardType(.decimalPad)
                .monospacedDigit()
            Text("mm").foregroundStyle(.secondary)
        }
    }

    private var pendingIsTooUncertain: Bool {
        guard case .naming = entry, let pending = session.pendingMeasurement else { return false }
        return Measuring.isTooUncertain(valueMM: pending.valueMM, toleranceMM: pending.toleranceMM)
    }

    private var title: LocalizedStringKey {
        if case .naming = entry { "New measurement" } else { "Add a measurement" }
    }

    private var canAdd: Bool {
        if case .naming = entry { return session.pendingMeasurement != nil }
        return MillimeterField.parse(text) != nil
    }

    private func add() {
        switch entry {
        case .naming:
            let typed = pendingIsTooUncertain ? MillimeterField.parse(text) : nil
            session.commitPending(label: label, prompt: prompt)
            if let typed { session.addTyped(typed, label: label, prompt: prompt) }
        case .typed:
            guard let value = MillimeterField.parse(text) else { return }
            session.addTyped(value, label: label, prompt: prompt)
        }
        dismiss()
    }
}

/// Lays its children out in rows, wrapping to the next row instead of clipping, so chips
/// keep their whole words at any width and text size.
struct WrappingHStack: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = rows(for: subviews, width: proposal.width ?? .infinity)
        let width = rows.map(\.width).max() ?? 0
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(0, rows.count - 1))
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(for: subviews, width: bounds.width) {
            var x = bounds.minX
            for index in row.indices {
                let size = subviews[index].sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(width: min(size.width, bounds.width), height: size.height))
                x += min(size.width, bounds.width) + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func rows(for subviews: Subviews, width: CGFloat) -> [Row] {
        var rows: [Row] = []
        var row = Row()
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(ProposedViewSize(width: width, height: nil))
            let itemWidth = min(size.width, width)
            if !row.indices.isEmpty && row.width + spacing + itemWidth > width {
                rows.append(row)
                row = Row()
            }
            row.width += (row.indices.isEmpty ? 0 : spacing) + itemWidth
            row.height = max(row.height, size.height)
            row.indices.append(index)
        }
        if !row.indices.isEmpty { rows.append(row) }
        return rows
    }
}
