// SPDX-License-Identifier: AGPL-3.0-only
import ProjectFormat
import CaptureKit
import ForgeUI
import SwiftUI
import TipKit

// The two goals and the AI level (forge D-45 update, 2026-12-12): Part · Scan as a segmented
// control over the camera, and Off · Help · Lead per capture, capped by the AI tier the device
// has.

extension CaptureGoal: @retroactive Identifiable {
    public var id: String { rawValue }

    var title: String {
        switch self {
        case .part: String(localized: "Part")
        case .scan: String(localized: "Scan")
        }
    }

    /// One line on what the goal makes, for VoiceOver and the panel.
    var summary: String {
        switch self {
        case .part: String(localized: "A part made to fit: describe it, measure it, type its sizes, in any order.")
        case .scan: String(localized: "A copy of an object’s shape, from photos all round or a guided walk-around.")
        }
    }

    var other: CaptureGoal { self == .part ? .scan : .part }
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

/// Part · Scan as a segmented control in a glass capsule over the camera, as Create's modes
/// looked before the two goals (Alex, forge-ios#175: "reminiscent of Apple's camera app and
/// felt native"). A tap switches; swiping across the camera also does.
struct GoalSwitcher: View {
    @Binding var goal: CaptureGoal

    var body: some View {
        Picker("Goal", selection: Binding(get: { goal }, set: { new in withAnimation(.snappy) { goal = new } })) {
            ForEach(CaptureGoal.allCases) { Text($0.title).tag($0) }
        }
        .pickerStyle(.segmented)
        .fixedSize()
        .padding(4)
        .glassEffect(.regular, in: .capsule)
        .accessibilityHint(goal.summary)
    }
}

/// Off · Help · Lead for this capture, as rows with what each does. Steps beyond the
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
            Text("AI")
        }
    }
}

/// The AI level as a small menu, for the typing page.
struct AIAssistanceMenu: View {
    @Binding var assistance: AIAssistance
    let tier: AITier

    var body: some View {
        Menu {
            Picker("AI", selection: $assistance) {
                ForEach(AIAssistance.allCases, id: \.self) { step in
                    Text(step.title).tag(step)
                        .selectionDisabled(step > tier.maximumAssistance)
                }
            }
        } label: {
            Label("AI \(assistance.title)", systemImage: "sparkles")
                .font(.footnote.weight(.medium))
        }
        .accessibilityLabel("AI")
        .accessibilityValue(assistance.title)
    }
}

// MARK: - Over the camera

/// The describe field over the camera: a real text field, so a tap types straight away in
/// every layout (forge-ios#122), and a button at its end that opens the panel.
struct DescribeBar: View {
    @Bindable var session: CaptureSession
    var focus: FocusState<Bool>.Binding
    let onOpen: () -> Void

    var body: some View {
        HStack(alignment: .bottom, spacing: 10) {
            TextField("Description", text: $session.description,
                      prompt: Text(session.goal == .scan ? "What are you scanning?" : "What do you want to make?").foregroundStyle(.white.opacity(0.6)),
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
                Image(systemName: "list.bullet.rectangle")
                    .font(.footnote.weight(.semibold))
                    .frame(width: 44, height: 44)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Details")
            .accessibilityValue(Text("\(session.record.dimensions.count) dimensions, \(session.record.photos.count) photos"))
        }
        .foregroundStyle(.white)
        .padding(.leading, 16)
        .padding(.trailing, 4)
        .frame(minHeight: 44)
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 22))
    }
}

// MARK: - The goal's section in the panel

/// The panel's section for the goal: Part's questions and prompts, or Scan's tips.
struct GoalSection: View {
    @Bindable var session: CaptureSession
    var onQuestions: () -> Void = {}
    var onMakeModel: (() -> Void)?
    var onAddFromPhotos: (() -> Void)?
    var onAddFromFiles: (() -> Void)?
    var supportsObjectCapture = false

    var body: some View {
        Section {
            switch session.goal {
            case .part: TipView(PartGoalTip())
            case .scan: TipView(ScanGoalTip())
            }
            switch session.goal {
            case .part:
                Button(action: onQuestions) {
                    Label("Answer a few questions", systemImage: "bubble.left.and.text.bubble.right")
                }
            case .scan:
                ScanTipsCard(photoCount: session.record.photos.count, photosBeingAdded: session.photosBeingAdded,
                             objectCaptureDone: session.record.objectCaptureImages != nil,
                             supportsObjectCapture: supportsObjectCapture,
                             prompt: session.coveragePrompt,
                             onMakeModel: onMakeModel,
                             onAddFromPhotos: onAddFromPhotos,
                             onAddFromFiles: onAddFromFiles)
            }
        } header: {
            Text(session.goal.title)
        } footer: {
            Text(session.goal.summary)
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
            .actionButton(.secondary)
        }
        if let onMakeModel {
            Button("Make a model", systemImage: "cube.transparent", action: onMakeModel)
                .actionButton(.primary)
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
            .navigationTitle("A few questions")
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
            messages.append(Message(author: .forge, text: String(localized: "That's what I need for now. Save it, or measure with the camera to add more.")))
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

extension CameraGoal {
    /// The camera engine's goal for a capture's (forge D-45): Part measures, Scan photographs.
    init(_ goal: CaptureGoal) {
        switch goal {
        case .part: self = .part
        case .scan: self = .scan
        }
    }
}

extension CaptureGoal {
    /// The person switched between Part and Scan; the goals' tips wait for it.
    static let changed = Tips.Event(id: "create.modeChanged")
}

/// Part's tip in the panel, once the person has switched goals.
struct PartGoalTip: Tip {
    var id: String { "create.mode.hybrid" }
    var title: Text { Text("Use everything at once") }
    var message: Text? { Text("Describe, measure, photograph and scan in one go. Each source is shown next to its value.") }
    var image: Image? { Image(systemName: "square.stack.3d.forward.dottedline") }
    var rules: [Rule] {
        [#Rule(TipsSetting.$showsTips) { $0 }, #Rule(CaptureGoal.changed) { $0.donations.count >= 1 }]
    }
    var options: [any TipOption] { [MaxDisplayCount(1)] }
}

/// Scan's tip in the panel, once the person has switched goals.
struct ScanGoalTip: Tip {
    var id: String { "create.mode.scan" }
    var title: Text { Text("Walk around it") }
    var message: Text? { Text("Take photos from every side, or let Object Capture guide you around the part.") }
    var image: Image? { Image(systemName: "cube.transparent") }
    var rules: [Rule] {
        [#Rule(TipsSetting.$showsTips) { $0 }, #Rule(CaptureGoal.changed) { $0.donations.count >= 1 }]
    }
    var options: [any TipOption] { [MaxDisplayCount(1)] }
}
