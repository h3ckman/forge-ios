// SPDX-License-Identifier: AGPL-3.0-only
import ForgeAI
import ForgeUI
import ProjectFormat
import SwiftUI

/// *Suggest values* (forge D-45, D-51): the description and measurements go to the chosen model
/// with `create.fill-template`; it proposes a template and parameter values, the app checks
/// them (`FilledTemplate`), and the person decides what to keep. The model never makes
/// geometry; values it chose enter the capture marked AI, naming the model.
@MainActor @Observable
final class TemplateAssistant {
    enum State {
        case idle
        case working(AIProviderLabel)
        case done(Suggestion)
        case failed(String)
    }

    struct Suggestion {
        var proposal: TemplateProposal
        var filled: FilledTemplate?
        var provider: AIProviderLabel
    }

    private(set) var state: State = .idle
    @ObservationIgnored private var task: Task<Void, Never>?

    func suggest(for session: CaptureSession, provider: any AIProvider, feature: FillTemplateFeature) {
        task?.cancel()
        let measurements = session.measurementsForAI
        let input = feature.input(description: session.description, measurements: measurements)
        let request = feature.request(input, assistance: session.aiAssistance == .lead ? "lead" : "help")
        state = .working(provider.label)
        task = Task {
            do {
                let result = try await provider.generate(request)
                let (proposal, filled) = feature.fill(result.output, measurementsMM: measurements.map(\.valueMM))
                state = .done(Suggestion(proposal: proposal, filled: filled, provider: result.provider))
            } catch AIError.cancelled {
                state = .idle
            } catch is CancellationError {
                state = .idle
            } catch {
                state = .failed(Self.explain(error))
            }
        }
    }

    func cancel() {
        task?.cancel()
        task = nil
        state = .idle
    }

    static func explain(_ error: any Error) -> String {
        switch error as? AIError {
        case .unavailable(let reason)?: reason
        case .notConfigured?: String(localized: "Add your Anthropic API key in Settings › AI.")
        case .authenticationFailed?: String(localized: "Anthropic didn't accept the API key. Check it in Settings › AI.")
        case .rateLimited?: String(localized: "Too many requests right now. Try again in a moment.")
        case .refused?: String(localized: "The model declined this request.")
        case .contextTooLarge?: String(localized: "The description is too long for this model.")
        case .invalidOutput?: String(localized: "The model's answer didn't make sense, so Thingforge didn't use it. Try again, or describe the part differently.")
        case .network?: String(localized: "Couldn't reach the model. Check the connection.")
        default: String(localized: "Something went wrong: \(String(describing: error))")
        }
    }
}

extension CaptureSession {
    /// The dimensions measured by the person or a sensor, for the model: AI's own values
    /// aren't sent back as facts.
    var measurementsForAI: [FillTemplateFeature.Measurement] {
        record.dimensions.compactMap { dimension in
            guard let best = dimension.best, !best.ai, best.source != .aiInferred else { return nil }
            return FillTemplateFeature.Measurement(label: dimension.label, valueMM: best.valueMM, source: best.source.rawValue, toleranceMM: best.toleranceMM)
        }
    }

    /// Adds AI's lengths to the capture as AI-inferred readings naming the model. Measured
    /// dimensions are left alone; defaults aren't added (nobody chose them). Returns how many
    /// were added, by their readings' ids.
    @discardableResult
    func apply(_ filled: FilledTemplate, from provider: AIProviderLabel) -> [UUID] {
        var added: [UUID] = []
        for value in filled.values where value.origin.isAI && value.parameter.unit == "mm" {
            guard case .number(let mm) = value.value else { continue }
            let label = value.parameter.description
            let alreadyMeasured = record.dimensions.contains {
                $0.label.caseInsensitiveCompare(label) == .orderedSame && $0.readings.contains { !$0.ai }
            }
            guard !alreadyMeasured else { continue }
            let reading = DimensionReading(valueMM: mm, source: .aiInferred, aiProvider: provider.name)
            add(reading, label: label)
            added.append(reading.id)
        }
        return added
    }
}

/// The suggestion: the template, each value with where it came from, what Forge adjusted,
/// the model's questions, and the AI label.
struct TemplateSuggestionSheet: View {
    let assistant: TemplateAssistant
    let onApply: (FilledTemplate, AIProviderLabel) -> Void
    let onRetry: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Suggested template")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(role: .close) { assistant.cancel(); dismiss() }
                    }
                    if case .done(let suggestion) = assistant.state, let filled = suggestion.filled, filled.problems.isEmpty {
                        ToolbarItem(placement: .confirmationAction) {
                            Button(role: .confirm) { onApply(filled, suggestion.provider); dismiss() }
                                .accessibilityLabel(Text("Use values"))
                        }
                    }
                }
        }
    }

    @ViewBuilder private var content: some View {
        switch assistant.state {
        case .idle:
            ContentUnavailableView("No suggestion", systemImage: "sparkles")
        case .working(let provider):
            VStack(spacing: 12) {
                ProgressView()
                Text("Asking \(provider.name)…")
                if provider.leavesDevice {
                    Text("Your description and measurements are being sent to \(provider.name).")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
            }
            .padding()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed(let message):
            ContentUnavailableView {
                Label("No suggestion", systemImage: "exclamationmark.triangle")
            } description: {
                Text(message)
            } actions: {
                Button("Try again", action: onRetry)
                    .actionButton(.primary)
            }
        case .done(let suggestion):
            SuggestionList(suggestion: suggestion)
        }
    }
}

private struct SuggestionList: View {
    let suggestion: TemplateAssistant.Suggestion

    var body: some View {
        List {
            Section {
                if let filled = suggestion.filled {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(filled.template.title).font(.headline)
                        Text(suggestion.proposal.summary).font(.subheadline).foregroundStyle(.secondary)
                    }
                } else {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("No template fits").font(.headline)
                        Text(suggestion.proposal.summary).font(.subheadline).foregroundStyle(.secondary)
                    }
                }
            } footer: {
                AILabel(provider: suggestion.provider)
            }

            if let filled = suggestion.filled {
                Section("Values") {
                    ForEach(filled.values) { value in
                        ValueRow(value: value, provider: suggestion.provider)
                    }
                }
                if !filled.problems.isEmpty {
                    Section("Needs fixing before the part can be built") {
                        ForEach(filled.problems, id: \.self) { Label($0, systemImage: "exclamationmark.triangle").foregroundStyle(.orange) }
                    }
                }
                if !filled.adjustments.isEmpty {
                    Section("Thingforge adjusted") {
                        ForEach(filled.adjustments, id: \.self) { Text($0).font(.footnote) }
                    }
                }
            }
            if !suggestion.proposal.questions.isEmpty {
                Section {
                    ForEach(suggestion.proposal.questions, id: \.self) { Label($0, systemImage: "questionmark.bubble") }
                } header: {
                    Text("Still wanted")
                } footer: {
                    Text("Measure or type these, then ask again.")
                }
            }
            Section {
            } footer: {
                Text("Using these values adds the lengths AI chose to this draft, marked AI. Measurements stay as they are. Building the part from a template comes with on-device design.")
            }
        }
    }
}

private struct ValueRow: View {
    let value: FilledTemplate.Value
    let provider: AIProviderLabel
    @Environment(\.displayUnits) private var units

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(value.parameter.description)
                if let note = value.note { Text(note).font(.caption).foregroundStyle(.secondary) }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(value.text(in: units)).monospacedDigit()
                origin
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var origin: some View {
        switch value.origin {
        case .measured:
            Text("measured").font(.caption.weight(.medium)).foregroundStyle(.green)
        case .default:
            Text("default").font(.caption).foregroundStyle(.secondary)
        case .described, .photo, .ai:
            Text(value.origin == .described ? "AI, from your words" : value.origin == .photo ? "AI, from photos" : "AI-inferred")
                .font(.caption.weight(.medium))
                .foregroundStyle(.purple)
        }
    }
}

extension FilledTemplate.Value {
    /// The value as the suggestion shows it, a length in the person's unit.
    func text(in units: DisplayUnits) -> String {
        switch value {
        case .number(let n): parameter.unit == "mm" ? units.length(n) : n.formatted()
        case .option(let o): o
        case .flag(let b): b ? String(localized: "Yes") : String(localized: "No")
        }
    }
}

/// "AI · Claude (claude-opus-5-5) · sent to Anthropic": every AI result says so (forge D-45).
struct AILabel: View {
    let provider: AIProviderLabel

    var body: some View {
        Label {
            Text(provider.leavesDevice
                 ? "Suggested by AI: \(provider.name)\(provider.model.map { " (\($0))" } ?? ""), sent from this device to its provider."
                 : "Suggested by AI: \(provider.name)\(provider.model.map { " (\($0))" } ?? ""). Nothing left this device.")
        } icon: {
            Image(systemName: "sparkles")
        }
        .font(.footnote)
        .foregroundStyle(.purple)
    }
}
