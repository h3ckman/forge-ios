// SPDX-License-Identifier: AGPL-3.0-only
import ProjectFormat
import CaptureKit
import SwiftUI

// The Create modes and the AI control (forge D-45 update): a mode carousel like the Camera
// app's, and Off · Help · Lead per mode, capped by the AI tier the device has.

extension CaptureMode: Identifiable {
    public var id: String { rawValue }

    var title: String {
        switch self {
        case .measure: String(localized: "Measure")
        case .scan: String(localized: "Scan")
        case .describe: String(localized: "Describe")
        case .hybrid: String(localized: "Hybrid")
        case .custom: String(localized: "Custom")
        }
    }

    /// One line on what the mode does, for VoiceOver and the mode's card.
    var summary: String {
        switch self {
        case .measure: String(localized: "Measure the dimensions that matter, with LiDAR or by typing them.")
        case .scan: String(localized: "Photos from every side, or a guided Object Capture walk-around.")
        case .describe: String(localized: "Answer a few questions about the part.")
        case .hybrid: String(localized: "Everything at once: describe, measure, photograph, scan.")
        case .custom: String(localized: "Set every dimension yourself.")
        }
    }
}

extension AIAssistance {
    var title: String {
        switch self {
        case .off: String(localized: "Off")
        case .help: String(localized: "Help")
        case .lead: String(localized: "Lead")
        }
    }

    var explanation: String {
        switch self {
        case .off: String(localized: "Only what you and the sensors measure.")
        case .help: String(localized: "Suggests values and fills gaps; you confirm. Measurements win.")
        case .lead: String(localized: "Drafts the part from little input; you correct it.")
        }
    }
}

extension AITier {
    /// The tier before `AIServices` has checked the device and settings.
    static var available: AITier { .none }

    /// What it takes to unlock `assistance` beyond this tier.
    func requirement(for assistance: AIAssistance) -> String? {
        guard assistance > maximumAssistance else { return nil }
        return assistance == .lead
            ? String(localized: "Needs your own Claude account (Settings › AI)")
            : String(localized: "Needs Apple Intelligence or your own Claude account")
    }
}

/// The modes along the bottom, like the Camera app's: tap one, swipe the camera, or (with
/// VoiceOver) swipe up and down.
struct ModeCarousel: View {
    @Binding var mode: CaptureMode
    var vertical = false

    var body: some View {
        let layout = vertical ? AnyLayout(VStackLayout(alignment: .trailing, spacing: 10)) : AnyLayout(HStackLayout(spacing: 18))
        layout {
            ForEach(CaptureMode.allCases) { candidate in
                Button {
                    withAnimation(.snappy) { mode = candidate }
                } label: {
                    Text(candidate.title.uppercased())
                        .font(.caption.weight(.semibold))
                        .tracking(0.6)
                        .foregroundStyle(candidate == mode ? Color.yellow : Color.white.opacity(0.85))
                        .padding(.vertical, 6)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, vertical ? 0 : 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Mode")
        .accessibilityValue(mode.title)
        .accessibilityHint(mode.summary)
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: mode = mode.next
            case .decrement: mode = mode.previous
            @unknown default: break
            }
        }
    }
}

extension CaptureMode {
    var next: CaptureMode {
        let all = Self.allCases
        return all[min(all.count - 1, all.firstIndex(of: self)! + 1)]
    }

    var previous: CaptureMode {
        let all = Self.allCases
        return all[max(0, all.firstIndex(of: self)! - 1)]
    }
}

/// Off · Help · Lead for the current mode. Steps beyond the available tier are shown,
/// disabled, with what they need.
struct AIControl: View {
    @Binding var assistance: AIAssistance
    let tier: AITier

    var body: some View {
        Menu {
            Section {
                ForEach(AIAssistance.allCases, id: \.self) { step in
                    Button {
                        assistance = step
                    } label: {
                        if step == assistance {
                            Label(step.title, systemImage: "checkmark")
                        } else {
                            Text(step.title)
                        }
                        Text(tier.requirement(for: step) ?? step.explanation)
                    }
                    .disabled(step > tier.maximumAssistance)
                }
            } header: {
                Text("AI in this mode")
            }
        } label: {
            Label {
                Text("AI \(assistance.title)")
            } icon: {
                Image(systemName: "sparkles")
            }
            .font(.footnote.weight(.semibold))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .glassEffect(.regular, in: .capsule)
            .foregroundStyle(.white)
        }
        .accessibilityLabel("AI assistance")
        .accessibilityValue(assistance.title)
        .accessibilityHint(assistance.explanation)
    }
}

// MARK: - Mode cards

/// Measure: the template's dimensions as a checklist, the next one called out.
struct MeasureGuideCard: View {
    @Bindable var session: CaptureSession
    let canMeasure: Bool
    let onPrompt: (DimensionPrompt) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let next = session.prompts.first {
                Text("Next: \(next.label)")
                    .font(.headline)
                Text(canMeasure
                     ? "Aim at one end and tap +, then the other end. Or type it."
                     : "Type each value. Measuring with the camera needs LiDAR.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                Label("Every dimension asked for is in", systemImage: "checkmark.circle")
                    .font(.headline)
            }
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(session.record.dimensions) { dimension in
                        if let best = dimension.best {
                            Label("\(dimension.label) \(ReadingText.value(best.valueMM))", systemImage: "checkmark")
                                .font(.footnote)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .glassEffect(.regular.tint(.green.opacity(0.35)), in: .capsule)
                        }
                    }
                    ForEach(session.prompts) { prompt in
                        Button(prompt.question, systemImage: "ruler") { onPrompt(prompt) }
                            .buttonStyle(.glass)
                            .controlSize(.small)
                            .accessibilityHint("Type this measurement")
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .glassEffect(.regular, in: .rect(cornerRadius: 22))
    }
}

/// Scan: what makes a good scan, in one card.
struct ScanTipsCard: View {
    let photoCount: Int
    /// Photos picked and still being stored.
    var photosBeingAdded = 0
    let objectCaptureDone: Bool
    let supportsObjectCapture: Bool
    /// A thin side from the last coverage check, to fill next.
    var prompt: PhotoCoverage.Gap?
    /// Shown once there's enough to build a model from.
    var onMakeModel: (() -> Void)?
    var onAddFromPhotos: (() -> Void)?
    var onAddFromFiles: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(objectCaptureDone ? "Object Capture images saved" : "Photos from every side")
                .font(.headline)
            if let prompt {
                Label(CoverageText.prompt(prompt), systemImage: "camera.viewfinder")
                    .font(.subheadline.bold())
            }
            if !objectCaptureDone {
                PhotoCountLine(count: photoCount, adding: photosBeingAdded)
            }
            Text(supportsObjectCapture
                 ? "Take photos all round, or Walk around for a guided Object Capture. Soft light, a plain background, the object still."
                 : "Take photos all round (20 or more, two heights): soft light, a plain background, the object still. Object Capture needs a device with LiDAR.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            HStack {
                if onAddFromPhotos != nil || onAddFromFiles != nil {
                    Menu {
                        if let onAddFromPhotos { Button("From Photos", systemImage: "photo.on.rectangle", action: onAddFromPhotos) }
                        if let onAddFromFiles { Button("From Files", systemImage: "folder", action: onAddFromFiles) }
                    } label: {
                        Label("Add photos", systemImage: "plus.rectangle.on.rectangle")
                    }
                    .buttonStyle(.glass)
                }
                if let onMakeModel {
                    Button("Make a model", systemImage: "cube.transparent", action: onMakeModel)
                        .buttonStyle(.glassProminent)
                }
            }
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .glassEffect(.regular, in: .rect(cornerRadius: 22))
        .accessibilityElement(children: .contain)
    }
}

/// "12 photos · 20+ to try, 50+ for a good model" on the Scan card; "12 photos · adding 17
/// more…" while picked photos are still being stored.
struct PhotoCountLine: View {
    let count: Int
    var adding = 0

    var body: some View {
        Group {
            if adding > 0 {
                Text("^[\(count) photo](inflect: true) · adding \(adding) more…")
            } else {
                switch PhotoRecommendation.level(for: count) {
                case .tooFew:
                    Text("^[\(count) photo](inflect: true) · \(PhotoRecommendation.minimum)+ to try, \(PhotoRecommendation.good)+ for a good model")
                case .enough:
                    Text("^[\(count) photo](inflect: true) · enough to try; \(PhotoRecommendation.good)+ is better")
                case .good, .detailed:
                    Text("^[\(count) photo](inflect: true) · good coverage")
                }
            }
        }
        .font(.caption.monospacedDigit())
        .foregroundStyle(.secondary)
    }
}

/// Describe: the field that pulls up into the conversation.
struct DescribeLauncherCard: View {
    let description: String
    let assistance: AIAssistance
    let onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: 10) {
                Image(systemName: "bubble.left.and.text.bubble.right")
                    .font(.title3)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(description.isEmpty ? String(localized: "Describe the part") : description)
                        .lineLimit(2)
                        .foregroundStyle(description.isEmpty ? .secondary : .primary)
                    Text(assistance == .off ? "Guided questions" : "Guided questions, AI \(assistance.title)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.up").foregroundStyle(.secondary).accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .glassEffect(.regular, in: .rect(cornerRadius: 22))
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens a conversation about the part")
    }
}

/// Custom: every dimension as a field to fill in.
struct CustomCard: View {
    @Bindable var session: CaptureSession

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Set the dimensions")
                .font(.headline)
            ForEach(session.record.dimensions) { dimension in
                HStack {
                    Text(dimension.label)
                    Spacer()
                    if let best = dimension.best {
                        Text(ReadingText.value(best.valueMM)).monospacedDigit()
                    }
                }
                .font(.subheadline)
                .accessibilityElement(children: .combine)
            }
            ForEach(session.prompts.prefix(3)) { prompt in
                CustomParameterRow(label: prompt.label) { session.addTyped($0, label: prompt.label, prompt: prompt) }
            }
            Text("Templates to start from come with on-device design.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .glassEffect(.regular, in: .rect(cornerRadius: 22))
    }
}

private struct CustomParameterRow: View {
    let label: String
    let onAdd: (Double) -> Void
    @State private var text = ""

    var body: some View {
        HStack {
            Text(label).font(.subheadline)
            Spacer()
            MillimeterField(text: $text) { onAdd($0); text = "" }
                .accessibilityLabel(Text("\(label), millimeters"))
        }
    }
}

// MARK: - Describe: the conversation

/// Guided questions about the part. With AI off they're scripted: what it is, then the
/// dimensions that matter for it, one at a time. With AI on, the assistant asks instead
/// (not built; the sheet says so).
struct DescribeChat: View {
    @Bindable var session: CaptureSession
    @Environment(\.dismiss) private var dismiss

    struct Message: Identifiable, Equatable {
        enum Author { case forge, person }
        let id = UUID()
        let author: Author
        let text: String
    }

    @State private var messages: [Message] = []
    @State private var reply = ""
    /// The dimension being asked for; `nil` while asking what the part is, or when done.
    @State private var asking: DimensionPrompt?
    @State private var done = false
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        if session.aiAssistance == .off {
                            Label("AI is off: these questions are fixed, and every answer is yours.", systemImage: "sparkles")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        ForEach(messages) { message in
                            Bubble(message: message).id(message.id)
                        }
                    }
                    .padding()
                }
                .onChange(of: messages) { _, messages in
                    if let last = messages.last { withAnimation { proxy.scrollTo(last.id, anchor: .bottom) } }
                }
            }
            .safeAreaInset(edge: .bottom) { composer }
            .navigationTitle("Describe")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .onAppear(perform: start)
        }
    }

    private var composer: some View {
        HStack(spacing: 8) {
            TextField(asking == nil ? "Type or dictate" : "Millimeters", text: $reply, axis: .vertical)
                .lineLimit(1...4)
                .keyboardType(asking == nil ? .default : .decimalPad)
                .focused($focused)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .glassEffect(.regular, in: .capsule)
            if asking != nil {
                Button("Skip") { skip() }.buttonStyle(.glass)
            }
            Button("Send", systemImage: "arrow.up") { send() }
                .labelStyle(.iconOnly)
                .buttonStyle(.glassProminent)
                .disabled(reply.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .padding()
        .disabled(done)
    }

    private func start() {
        guard messages.isEmpty else { return }
        if session.description.isEmpty {
            messages.append(Message(author: .forge, text: String(localized: "What are you making, and what does it attach to or hold?")))
            focused = true
        } else {
            messages.append(Message(author: .forge, text: String(localized: "You described: \(session.description)")))
            askNext()
        }
    }

    private func send() {
        let text = reply.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        reply = ""
        messages.append(Message(author: .person, text: text))
        if let prompt = asking {
            guard let value = MillimeterField.parse(text) else {
                messages.append(Message(author: .forge, text: String(localized: "I need a number in millimeters, like 25.4. Or skip this one.")))
                return
            }
            session.addTyped(value, label: prompt.label, prompt: prompt)
        } else {
            session.description = session.description.isEmpty ? text : session.description + " " + text
        }
        askNext()
    }

    private func skip() {
        guard let prompt = asking else { return }
        skipped.insert(prompt.id)
        messages.append(Message(author: .person, text: String(localized: "Skip")))
        askNext()
    }

    @State private var skipped: Set<String> = []

    private func askNext() {
        let answered = Set(session.record.dimensions.filter { !$0.readings.isEmpty }.compactMap(\.prompt))
        if let next = DimensionPrompt.suggested(for: session.description, answered: answered.union(skipped), limit: 1).first {
            asking = next
            messages.append(Message(author: .forge, text: next.question))
            focused = true
        } else {
            asking = nil
            done = true
            messages.append(Message(author: .forge, text: String(localized: "That's what I need for now. Save it, or switch to Measure or Scan to add more.")))
        }
    }
}

private struct Bubble: View {
    let message: DescribeChat.Message

    var body: some View {
        HStack {
            if message.author == .person { Spacer(minLength: 40) }
            Text(message.text)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(message.author == .person ? AnyShapeStyle(.tint) : AnyShapeStyle(.fill.secondary), in: .rect(cornerRadius: 16))
                .foregroundStyle(message.author == .person ? .white : .primary)
            if message.author == .forge { Spacer(minLength: 40) }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(message.author == .forge ? "Forge: \(message.text)" : "You: \(message.text)"))
    }
}
