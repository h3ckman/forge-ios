// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// A short task in steps (forge D-49): each step explains itself, shows when it's already
/// done, and offers Do it for me (the app acts), Show me how (a help page), and Skip.
/// Progress shows throughout; the end lists what was done and skipped. Nothing blocks:
/// Close works at any step. Spec: forge `design/components/assistant-sheet.md`.
public struct AssistantSheet: View {
    private let assistant: GuidanceEntry
    @Environment(\.guidance) private var guidance
    @Environment(\.dismiss) private var dismiss
    @State private var index = 0
    @State private var outcomes: [String: Outcome] = [:]
    @State private var working = false
    @State private var helpPage: HelpPage?

    enum Outcome: Hashable { case done, skipped, failed }

    public init(_ assistant: GuidanceEntry) { self.assistant = assistant }

    private var steps: [AssistantStep] { assistant.steps }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
                    progress
                    if index < steps.count { stepView(steps[index]).id(steps[index].id) } else { summary }
                }
                .padding(Tokens.Spacing.l)
                .frame(maxWidth: 600, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .background(Tokens.Color.background)
            .navigationTitle(assistant.title.resolved())
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(String(localized: "Close", bundle: .module, comment: "Assistant: close the sheet")) { dismiss() }
                }
            }
            .navigationDestination(item: $helpPage) { HelpView($0) }
        }
        .presentationDetents([.medium, .large])
    }

    private var progress: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
            ProgressView(value: Double(min(index, steps.count)), total: Double(max(steps.count, 1)))
                .tint(Color(Tokens.Color.accent))
            Text(index < steps.count
                 ? String(localized: "Step \(index + 1) of \(steps.count)", bundle: .module, comment: "Assistant progress")
                 : String(localized: "All steps", bundle: .module, comment: "Assistant progress at the end"))
                .font(.forge(Tokens.Typography.caption))
                .foregroundStyle(Tokens.Color.Text.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    private func stepView(_ step: AssistantStep) -> some View {
        let done = isDone(step)
        return VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            Text(step.title.resolved())
                .font(.forge(Tokens.Typography.title))
                .accessibilityAddTraits(.isHeader)
            Text(step.message.resolved()).font(.forge(Tokens.Typography.body))
            if done {
                Label(String(localized: "Done", bundle: .module, comment: "Assistant step status"), systemImage: "checkmark.circle.fill")
                    .foregroundStyle(Tokens.Color.Status.success)
            } else if outcomes[step.id] == .failed {
                Label(String(localized: "That didn't work. Try again, or see how to do it yourself.", bundle: .module,
                             comment: "Assistant: Do it for me failed"),
                      systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(Tokens.Color.Status.warning)
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Tokens.Spacing.s) { buttons(step, done: done) }
                VStack(alignment: .leading, spacing: Tokens.Spacing.s) { buttons(step, done: done) }
            }
            .padding(.top, Tokens.Spacing.s)
        }
    }

    @ViewBuilder private func buttons(_ step: AssistantStep, done: Bool) -> some View {
        if done {
            Button(String(localized: "Next", bundle: .module, comment: "Assistant: next step")) { advance() }
                .buttonStyle(.borderedProminent)
        } else {
            if let action = step.doIt {
                Button { Task { await doIt(step, action) } } label: {
                    if working {
                        ProgressView()
                    } else {
                        Label(String(localized: "Do it for me", bundle: .module, comment: "Assistant: the app does the step"),
                              systemImage: "wand.and.stars")
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(working)
            }
            if let topic = step.help, let page = guidance?.helpPage(topic) {
                Button(String(localized: "Show me how", bundle: .module, comment: "Assistant: open the step's help page"),
                       systemImage: "book") { helpPage = page }
                    .buttonStyle(.bordered)
            }
            if step.skippable {
                Button(String(localized: "Skip", bundle: .module, comment: "Assistant: skip the step")) {
                    outcomes[step.id] = .skipped
                    advance()
                }
                .buttonStyle(.borderless)
            }
        }
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            ForEach(steps) { step in
                let done = isDone(step)
                Label {
                    Text(step.title.resolved())
                } icon: {
                    Image(systemName: done ? "checkmark.circle.fill" : "arrow.uturn.forward.circle")
                        .foregroundStyle(done ? Tokens.Color.Status.success : Tokens.Color.Text.secondary)
                }
                .accessibilityValue(done
                    ? String(localized: "Done", bundle: .module, comment: "Assistant step status")
                    : String(localized: "Skipped", bundle: .module, comment: "Assistant step status"))
            }
            Button(String(localized: "Finish", bundle: .module, comment: "Assistant: close at the end")) { dismiss() }
                .buttonStyle(.borderedProminent)
                .padding(.top, Tokens.Spacing.s)
        }
    }

    private func isDone(_ step: AssistantStep) -> Bool {
        outcomes[step.id] == .done || step.check.map { guidance?.fact($0) == .bool(true) } == true
    }

    private func doIt(_ step: AssistantStep, _ action: String) async {
        working = true
        let worked = await guidance?.performAction(action) ?? false
        working = false
        outcomes[step.id] = worked ? .done : .failed
        AccessibilityNotification.Announcement(worked
            ? String(localized: "Done", bundle: .module, comment: "Assistant step status")
            : String(localized: "That didn't work. Try again, or see how to do it yourself.", bundle: .module,
                     comment: "Assistant: Do it for me failed")).post()
    }

    private func advance() {
        withAnimation(.forge()) { index += 1 }
    }
}
