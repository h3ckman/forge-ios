// SPDX-License-Identifier: AGPL-3.0-only
import ProjectFormat
import CaptureKit
import ForgeUI
import SwiftUI

// The Create modes and the AI control (forge D-45 update): a mode picker under the camera,
// and Off · Help · Lead per mode, capped by the AI tier the device has.

extension CaptureMode: @retroactive Identifiable {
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

/// The modes, as a segmented control when it fits (a phone held upright, an iPad) and a menu
/// otherwise (larger text, a phone on its side). Swiping across the camera also changes mode.
struct ModePicker: View {
    @Binding var mode: CaptureMode
    /// Always the menu, for the narrow trailing column of a phone on its side.
    var menuOnly = false

    var body: some View {
        ViewThatFits(in: .horizontal) {
            if !menuOnly { segmented }
            menu
        }
        .accessibilityHint(mode.summary)
    }

    private var selection: Binding<CaptureMode> {
        Binding(get: { mode }, set: { new in withAnimation(.snappy) { mode = new } })
    }

    private var segmented: some View {
        Picker("Mode", selection: selection) {
            ForEach(CaptureMode.allCases) { Text($0.title).tag($0) }
        }
        .pickerStyle(.segmented)
        .fixedSize()
        .padding(4)
        .glassEffect(.regular, in: .capsule)
    }

    private var menu: some View {
        Menu {
            Picker("Mode", selection: selection) {
                ForEach(CaptureMode.allCases) { Label($0.title, systemImage: $0.symbol).tag($0) }
            }
        } label: {
            HStack(spacing: 6) {
                Text(mode.title)
                Image(systemName: "chevron.up.chevron.down").imageScale(.small).accessibilityHidden(true)
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .frame(minHeight: 44)
            .glassEffect(.regular, in: .capsule)
        }
        .accessibilityLabel("Mode")
        .accessibilityValue(mode.title)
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

    var symbol: String {
        switch self {
        case .measure: "ruler"
        case .scan: "rotate.3d"
        case .describe: "text.bubble"
        case .hybrid: "square.stack.3d.up"
        case .custom: "slider.horizontal.3"
        }
    }
}

/// "AI Off" in the status row. The choice itself sits in the panel, in a list that stays
/// readable over the camera.
struct AIChip: View {
    let assistance: AIAssistance
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label {
                Text("AI \(assistance.title)")
            } icon: {
                Image(systemName: "sparkles")
            }
            .font(.footnote.weight(.semibold))
            .fixedSize()
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .frame(minHeight: 32)
            .glassEffect(.regular.interactive(), in: .capsule)
            .foregroundStyle(.white)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("AI assistance")
        .accessibilityValue(assistance.title)
        .accessibilityHint("Shows the AI choices for this mode")
    }
}

/// Off · Help · Lead for the current mode, as rows with what each does. Steps beyond the
/// available tier are shown, disabled, with what they need.
struct AIAssistanceSection: View {
    @Binding var assistance: AIAssistance
    let tier: AITier

    var body: some View {
        Section {
            ForEach(AIAssistance.allCases, id: \.self) { step in
                Button {
                    assistance = step
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(step.title)
                            Text(tier.requirement(for: step) ?? step.explanation)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if step == assistance {
                            Image(systemName: "checkmark").foregroundStyle(.tint).accessibilityHidden(true)
                        }
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .disabled(step > tier.maximumAssistance)
                .accessibilityAddTraits(step == assistance ? .isSelected : [])
            }
        } header: {
            Text("AI in this mode")
        }
    }
}

// MARK: - Over the camera

extension CaptureMode {
    /// Describe and Hybrid lead with words: their line over the camera is the description
    /// itself, typed in place.
    var describesOverCamera: Bool { self == .describe || self == .hybrid }
}

/// Describe and Hybrid's line over the camera: a real text field for the description, so a
/// tap types straight away in every layout, and a button for the rest (Describe's questions,
/// or the panel). forge-ios#122.
struct DescribeBar: View {
    @Bindable var session: CaptureSession
    var focus: FocusState<Bool>.Binding
    let onOpen: () -> Void

    var body: some View {
        HStack(alignment: .bottom, spacing: 10) {
            Image(systemName: session.mode.symbol)
                .font(.body.weight(.semibold))
                .frame(width: 24, height: 44)
                .accessibilityHidden(true)
            TextField("Description", text: $session.description,
                      prompt: Text("Describe the part").foregroundStyle(.white.opacity(0.6)),
                      axis: .vertical)
                // A fixed limit: changing it with focus rebuilds the field and drops the focus.
                .lineLimit(1...3)
                .font(.subheadline.weight(.semibold))
                .focused(focus)
                .submitLabel(.done)
                // A field that grows to several lines takes Return as a new line; here it
                // means done, as its key says.
                .onChange(of: session.description) { _, text in
                    guard text.contains("\n") else { return }
                    focus.wrappedValue = false
                    // After editing ends: the field doesn't redraw text changed under it while
                    // it's being edited, and would keep the empty second line.
                    Task { @MainActor in
                        session.description = text.replacingOccurrences(of: "\n", with: " ")
                            .trimmingCharacters(in: .whitespaces)
                    }
                }
                .padding(.vertical, 12)
                .accessibilityLabel("Description")
            Button(action: onOpen) {
                Image(systemName: session.mode == .describe ? "bubble.left.and.text.bubble.right" : "chevron.up")
                    .font(.footnote.weight(.semibold))
                    .frame(width: 44, height: 44)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(session.mode == .describe ? "Answer questions about the part" : "Show this mode’s controls")
        }
        .foregroundStyle(.white)
        .padding(.leading, 14)
        .padding(.trailing, 4)
        .frame(minHeight: 44)
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 22))
    }
}

/// The one line above the modes: where the current mode stands. Tapping it opens the panel
/// with the mode's controls (a sheet on a phone, the inspector column on wider windows).
struct ModeSummaryBar: View {
    @Bindable var session: CaptureSession
    let onOpen: () -> Void
    /// Shown once there's enough to build a model from.
    var onMakeModel: (() -> Void)?

    var body: some View {
        HStack(spacing: 10) {
            Button(action: onOpen) {
                HStack(spacing: 10) {
                    Image(systemName: session.mode.symbol)
                        .font(.body.weight(.semibold))
                        .frame(width: 24)
                        .accessibilityHidden(true)
                    title
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.up")
                        .font(.footnote.weight(.semibold))
                        .accessibilityHidden(true)
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .frame(minHeight: 44)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Shows this mode’s controls")
            if let onMakeModel {
                Button("Make a model", systemImage: "cube.transparent", action: onMakeModel)
                    .buttonStyle(.glassProminent)
                    .fixedSize()
                    .padding(.trailing, 6)
            }
        }
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 22))
    }

    private var title: Text {
        switch session.mode {
        case .measure:
            if let next = session.prompts.first { return Text("Next: \(next.label)") }
            return Text("Every dimension asked for is in")
        case .scan:
            if session.record.objectCaptureImages != nil { return Text("Object Capture images saved") }
            return PhotoCountLine.short(session.record.photos.count)
        case .describe, .hybrid:
            return session.description.isEmpty ? Text("Describe the part") : Text(session.description)
        case .custom:
            return Text("^[\(session.record.dimensions.count) dimension](inflect: true) set")
        }
    }
}

// MARK: - The mode's section in the panel

/// What the panel shows first: the current mode's controls, in list rows with the system's
/// opaque backgrounds so they read the same over any camera image.
struct ModeSection: View {
    @Bindable var session: CaptureSession
    let canMeasure: Bool
    var onPrompt: (DimensionPrompt) -> Void = { _ in }
    /// Asks the AI for a template (Help mode); `nil` when AI is off or not ready.
    var onSuggest: (() -> Void)?
    var onQuestions: () -> Void = {}
    var onMakeModel: (() -> Void)?
    var onAddFromPhotos: (() -> Void)?
    var onAddFromFiles: (() -> Void)?
    var supportsObjectCapture = false

    var body: some View {
        Section {
            GuideTipView("create.mode.\(session.mode.rawValue)")
            switch session.mode {
            case .measure: measure
            case .scan:
                ScanTipsCard(photoCount: session.record.photos.count, photosBeingAdded: session.photosBeingAdded,
                             objectCaptureDone: session.record.objectCaptureImages != nil,
                             supportsObjectCapture: supportsObjectCapture,
                             prompt: session.coveragePrompt,
                             onMakeModel: onMakeModel,
                             onAddFromPhotos: onAddFromPhotos,
                             onAddFromFiles: onAddFromFiles)
            case .describe:
                Button(action: onQuestions) {
                    Label {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Answer questions about the part")
                            Text(session.aiAssistance == .off ? "Guided questions" : "Guided questions, AI \(session.aiAssistance.title)")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    } icon: {
                        Image(systemName: "bubble.left.and.text.bubble.right")
                    }
                }
            case .hybrid: hybrid
            case .custom:
                Text("Type each dimension under Still wanted, or add your own. Templates to start from come with on-device design.")
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text(session.mode.title)
        } footer: {
            Text(session.mode.summary)
        }
    }

    @ViewBuilder private var measure: some View {
        if let next = session.prompts.first {
            VStack(alignment: .leading, spacing: 4) {
                Text("Next: \(next.label)").font(.headline)
                Text(canMeasure
                     ? "Aim at one end and tap +, then the other end. Or type it."
                     : "Type each value. Measuring with the camera needs LiDAR.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            promptRows
        } else {
            Label("Every dimension asked for is in", systemImage: "checkmark.circle")
        }
    }

    @ViewBuilder private var hybrid: some View {
        if session.aiAssistance == .off && session.tier == .none {
            Label("AI fills gaps and corrects here once it’s available. Everything else works now.", systemImage: "sparkles")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        if let onSuggest, !session.description.isEmpty {
            Button("Suggest a template", systemImage: "sparkles", action: onSuggest)
                .tint(.purple)
                .accessibilityHint("AI proposes a template and values; you choose what to keep")
        }
        if session.description.isEmpty {
            Text("Describe the part, then measure what matters for it.")
                .foregroundStyle(.secondary)
        } else {
            promptRows
        }
    }

    private var promptRows: some View {
        ForEach(session.prompts) { prompt in
            Button(prompt.question, systemImage: "ruler") { onPrompt(prompt) }
                .accessibilityHint("Type this measurement")
        }
    }
}

/// Scan: what makes a good scan, in one row of the mode's section.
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
            ViewThatFits(in: .horizontal) {
                HStack { buttons }
                VStack(alignment: .leading) { buttons }
            }
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private var buttons: some View {
        if onAddFromPhotos != nil || onAddFromFiles != nil {
            Menu {
                if let onAddFromPhotos { Button("From Photos", systemImage: "photo.on.rectangle", action: onAddFromPhotos) }
                if let onAddFromFiles { Button("From Files", systemImage: "folder", action: onAddFromFiles) }
            } label: {
                Label("Add photos", systemImage: "plus.rectangle.on.rectangle")
            }
            .buttonStyle(.bordered)
        }
        if let onMakeModel {
            Button("Make a model", systemImage: "cube.transparent", action: onMakeModel)
                .buttonStyle(.borderedProminent)
        }
    }
}

/// "12 photos · 20+ to try, 50+ for a good model" in the Scan section; "12 photos · adding 17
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

    /// The same, short enough for the line over the camera: "12 photos · 20+ to try".
    static func short(_ count: Int) -> Text {
        switch PhotoRecommendation.level(for: count) {
        case .tooFew: Text("^[\(count) photo](inflect: true) · \(PhotoRecommendation.minimum)+ to try")
        case .enough: Text("^[\(count) photo](inflect: true) · enough to try")
        case .good, .detailed: Text("^[\(count) photo](inflect: true) · good coverage")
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
        .accessibilityLabel(Text(message.author == .forge ? "Thingforge: \(message.text)" : "You: \(message.text)"))
    }
}
