// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// A short task in steps (forge D-49): each step explains itself, shows when it's already
/// done, and offers Do it for me (the app acts), Show me how (a help page), and Skip; or asks
/// a question with choices; or explains and moves on. Progress shows throughout; the end
/// lists what was done, chosen and skipped. Nothing blocks: Close works at any step, and a
/// walkthrough with `finishEarly` offers it on the first step too. Spec: forge
/// `design/components/walkthrough-sheet.md`.
public struct WalkthroughSheet: View {
    private let walkthrough: GuideEntry
    private let detents: Set<PresentationDetent>
    @Environment(\.appGuides) private var guides
    @Environment(\.dismiss) private var dismiss
    @State private var index: Int
    @State private var outcomes: [String: Outcome] = [:]
    @State private var working: String?
    @State private var helpPage: HelpPage?
    @State private var opened: OpenedScreen?
    @State private var viewport: CGFloat = 0

    enum Outcome: Hashable { case done, skipped, failed }

    /// - Parameters:
    ///   - startingAt: the step to show first; previews and snapshot tests show later steps.
    ///   - detents: the sheet's heights on a phone.
    public init(_ walkthrough: GuideEntry, startingAt: Int = 0, detents: Set<PresentationDetent> = [.medium, .large]) {
        self.walkthrough = walkthrough
        self.detents = detents
        _index = State(initialValue: startingAt)
    }

    /// The steps whose `when` holds; a walkthrough with no guides in the environment
    /// shows only the steps without one.
    private var steps: [WalkthroughStep] {
        walkthrough.steps.filter { step in guides?.holds(step.when) ?? (step.when == nil) }
    }

    /// The steps that count in the progress: all but a hero opening.
    private var flowSteps: [WalkthroughStep] { steps.filter { $0.style != .hero } }

    private var hero: WalkthroughStep? {
        index < steps.count && steps[index].style == .hero ? steps[index] : nil
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                if let hero {
                    heroView(hero)
                        .padding(Tokens.Spacing.l)
                        .frame(maxWidth: 480)
                        .frame(maxWidth: .infinity, minHeight: viewport)
                        .id(hero.id)
                } else {
                    VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
                        progress
                        if index < steps.count { stepView(steps[index]).id(steps[index].id) } else { summary }
                    }
                    .padding(Tokens.Spacing.l)
                    .frame(maxWidth: 600, alignment: .leading)
                    .frame(maxWidth: .infinity)
                }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { viewport = $0 }
            .background(Tokens.Color.background)
            .navigationTitle(hero == nil ? walkthrough.title.resolved() : "")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                if hero == nil {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(String(localized: "Close", bundle: .module, comment: "Walkthrough: close the sheet")) { dismiss() }
                    }
                }
            }
            .navigationDestination(item: $helpPage) { HelpView($0) }
            .navigationDestination(item: $opened) { $0.view }
        }
        .presentationDetents(detents)
    }

    private var progress: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
            let done = steps.prefix(index).filter { $0.style != .hero }.count
            ProgressView(value: Double(done), total: Double(max(flowSteps.count, 1)))
                .tint(Color(Tokens.Color.accent))
            Text(index < steps.count
                 ? String(localized: "Step \(done + 1) of \(flowSteps.count)", bundle: .module, comment: "Walkthrough progress")
                 : String(localized: "All steps", bundle: .module, comment: "Walkthrough progress at the end"))
                .font(.footnote)
                .foregroundStyle(Tokens.Color.Text.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Hero

    /// The opening of a walkthrough like the welcome: the walkthrough's mark, a large title,
    /// the badge with the step's symbol, and a big primary button over a quiet way out.
    private func heroView(_ step: WalkthroughStep) -> some View {
        VStack(spacing: Tokens.Spacing.l) {
            Spacer(minLength: Tokens.Spacing.xl)
            HeroMark(symbol: walkthrough.symbol ?? "sparkles")
            Text(step.title.resolved())
                .font(.largeTitle.bold())
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
            if let badge = step.badge {
                Label(badge.resolved(), systemImage: step.symbol ?? "lock.shield")
                    .font(.forge(Tokens.Typography.headline))
                    .foregroundStyle(Tokens.Color.accentText)
            }
            Text(step.message.resolved())
                .font(.forge(Tokens.Typography.body))
                .foregroundStyle(Tokens.Color.Text.secondary)
                .multilineTextAlignment(.center)
            Spacer(minLength: Tokens.Spacing.xl)
            VStack(spacing: Tokens.Spacing.s) {
                Button { finish(step, as: .done) } label: {
                    Text((step.next ?? walkthrough.title).resolved()).frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                if let early = walkthrough.finishEarly {
                    Button { dismiss() } label: { Text(early.resolved()).frame(maxWidth: .infinity) }
                        .buttonStyle(.borderless)
                        .controlSize(.large)
                }
                if let topic = step.help, let page = guides?.helpPage(topic) {
                    Button { helpPage = page } label: {
                        Text(String(localized: "Learn more", bundle: .module, comment: "Walkthrough: open the step's help page"))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderless)
                    .controlSize(.large)
                }
            }
        }
    }

    // MARK: Step

    private func stepView(_ step: WalkthroughStep) -> some View {
        let done = isDone(step)
        return VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            if let symbol = step.symbol {
                Image(systemName: symbol)
                    .font(.system(size: 44))
                    .foregroundStyle(Tokens.Color.accent)
                    .accessibilityHidden(true)
            }
            Text(step.title.resolved())
                .font(.forge(Tokens.Typography.title))
                .accessibilityAddTraits(.isHeader)
            Text(step.message.resolved()).font(.forge(Tokens.Typography.body))
            if !step.choices.isEmpty {
                choices(step)
            } else if done, step.next == nil {
                Label(String(localized: "Done", bundle: .module, comment: "Walkthrough step status"), systemImage: "checkmark.circle.fill")
                    .foregroundStyle(Tokens.Color.Status.success)
            }
            if outcomes[step.id] == .failed {
                Label(String(localized: "That didn't work. Try again, or see how to do it yourself.", bundle: .module,
                             comment: "Walkthrough: Do it for me failed"),
                      systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(Tokens.Color.Status.warning)
            }
            VStack(spacing: Tokens.Spacing.s) { buttons(step, done: done) }
                .controlSize(.large)
                .padding(.top, Tokens.Spacing.s)
            if let footer = step.footer {
                Text(footer.resolved())
                    .font(.footnote)
                    .foregroundStyle(Tokens.Color.Text.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    /// The step's buttons, one per row at full width: the main action first, then the others.
    @ViewBuilder private func buttons(_ step: WalkthroughStep, done: Bool) -> some View {
        if let next = step.next {
            Button { finish(step, as: .done) } label: { Text(next.resolved()).frame(maxWidth: .infinity) }
                .buttonStyle(.borderedProminent)
        } else if done {
            Button { advance() } label: {
                Text(String(localized: "Next", bundle: .module, comment: "Walkthrough: next step")).frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
        } else if let action = step.doIt {
            Button { Task { await doIt(step, action) } } label: {
                Group {
                    if working == step.id {
                        ProgressView()
                    } else {
                        Label(String(localized: "Do it for me", bundle: .module, comment: "Walkthrough: the app does the step"),
                              systemImage: "wand.and.stars")
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(working != nil)
        }
        if index == 0, let early = walkthrough.finishEarly {
            Button { dismiss() } label: { Text(early.resolved()).frame(maxWidth: .infinity) }
                .buttonStyle(.bordered)
        }
        if let topic = step.help, let page = guides?.helpPage(topic) {
            Button { helpPage = page } label: {
                Label(step.doIt == nil
                      ? String(localized: "Learn more", bundle: .module, comment: "Walkthrough: open the step's help page")
                      : String(localized: "Show me how", bundle: .module, comment: "Walkthrough: open the step's help page"),
                      systemImage: "book")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
        }
        if step.skippable, !done, step.next == nil {
            Button { finish(step, as: .skipped) } label: {
                Text(String(localized: "Skip", bundle: .module, comment: "Walkthrough: skip the step")).frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderless)
        }
    }

    // MARK: Choices

    private func choices(_ step: WalkthroughStep) -> some View {
        let chosen = chosenID(step)
        return VStack(spacing: Tokens.Spacing.s) {
            ForEach(step.choices.filter { guides?.holds($0.when) ?? ($0.when == nil) }) { choice in
                Button { Task { await pick(choice, in: step) } } label: {
                    ChoiceRow(choice: choice, detail: choice.detail.flatMap(detailText), isChosen: chosen == choice.id,
                              isWorking: working == choice.id)
                }
                .buttonStyle(.plain)
                .disabled(working != nil)
                .accessibilityAddTraits(chosen == choice.id ? .isSelected : [])
            }
        }
    }

    private func pick(_ choice: GuideChoice, in step: WalkthroughStep) async {
        if let screen = choice.opens {
            let view = guides?.destination(screen) { completed in
                opened = nil
                if completed { choose(choice, in: step) }
            }
            if let view { opened = OpenedScreen(id: screen, view: view) } else { fail(step) }
            return
        }
        if let action = choice.perform {
            working = choice.id
            let worked = await guides?.perform(action) ?? false
            working = nil
            guard worked else { return fail(step) }
        }
        choose(choice, in: step)
    }

    private func choose(_ choice: GuideChoice, in step: WalkthroughStep) {
        if let fact = step.choiceFact { guides?.set(fact, to: .string(choice.id)) }
        AccessibilityNotification.Announcement(choice.title.resolved()).post()
        finish(step, as: .done)
    }

    private func chosenID(_ step: WalkthroughStep) -> String? {
        guard let fact = step.choiceFact, case .string(let id) = guides?.fact(fact) else { return nil }
        return id
    }

    private func detailText(_ fact: String) -> String? {
        if case .string(let text) = guides?.fact(fact) { text } else { nil }
    }

    // MARK: End

    private var summary: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            if let outro = walkthrough.outro {
                Text(outro.resolved()).font(.forge(Tokens.Typography.body))
            }
            ForEach(steps.filter { $0.next == nil }) { step in
                let done = isDone(step)
                let choice = chosenID(step).flatMap { id in step.choices.first { $0.id == id } }
                Label {
                    LabeledContent(step.title.resolved(), value: choice?.title.resolved() ?? "")
                } icon: {
                    Image(systemName: done ? "checkmark.circle.fill" : "arrow.uturn.forward.circle")
                        .foregroundStyle(done ? Tokens.Color.Status.success : Tokens.Color.Text.secondary)
                }
                .accessibilityElement(children: .combine)
                .accessibilityValue(choice?.title.resolved() ?? (done
                    ? String(localized: "Done", bundle: .module, comment: "Walkthrough step status")
                    : String(localized: "Skipped", bundle: .module, comment: "Walkthrough step status")))
            }
            if let footer = walkthrough.footer {
                Text(footer.resolved())
                    .font(.subheadline)
                    .foregroundStyle(Tokens.Color.Text.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Button { dismiss() } label: {
                Text(String(localized: "Finish", bundle: .module, comment: "Walkthrough: close at the end")).frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .padding(.top, Tokens.Spacing.s)
        }
    }

    private func isDone(_ step: WalkthroughStep) -> Bool {
        outcomes[step.id] == .done || step.check.map { guides?.fact($0) == .bool(true) } == true || chosenID(step) != nil
    }

    private func doIt(_ step: WalkthroughStep, _ action: String) async {
        working = step.id
        let worked = await guides?.perform(action) ?? false
        working = nil
        if worked { finish(step, as: .done) } else { fail(step) }
        AccessibilityNotification.Announcement(worked
            ? String(localized: "Done", bundle: .module, comment: "Walkthrough step status")
            : String(localized: "That didn't work. Try again, or see how to do it yourself.", bundle: .module,
                     comment: "Walkthrough: Do it for me failed")).post()
    }

    private func fail(_ step: WalkthroughStep) { outcomes[step.id] = .failed }

    /// Records the step's outcome; a step done by its own button or a choice moves on.
    private func finish(_ step: WalkthroughStep, as outcome: Outcome) {
        outcomes[step.id] = outcome
        if outcome != .done || step.doIt == nil { advance() }
    }

    private func advance() {
        withAnimation(.forge()) { index += 1 }
    }
}

/// The walkthrough's mark in an accent halo that glows up once on arrival; still with Reduce
/// Motion.
private struct HeroMark: View {
    let symbol: String
    @Environment(\.accessibilityReduceMotion) private var systemReducesMotion
    @Environment(\.guideReducesMotion) private var reducesMotion
    @State private var glowing = false

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 56, weight: .medium))
            .foregroundStyle(Tokens.Color.accent)
            .frame(width: 120, height: 120)
            .background(Color(Tokens.Color.accent).opacity(0.12), in: Circle())
            .shadow(color: Color(Tokens.Color.accent).opacity(glowing ? 0.45 : 0.2), radius: glowing ? 28 : 14)
            .accessibilityHidden(true)
            .onAppear {
                guard !(reducesMotion ?? systemReducesMotion) else { return }
                withAnimation(.easeInOut(duration: 1.2)) { glowing = true }
                withAnimation(.easeInOut(duration: 1.2).delay(1.2)) { glowing = false }
            }
    }
}

/// An app screen pushed for a choice's `opens`.
private struct OpenedScreen: Identifiable, Hashable {
    let id: String
    let view: AnyView
    static func == (a: Self, b: Self) -> Bool { a.id == b.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

/// One answer to a step's question: its symbol, title, explanation and detail (such as a
/// download size), and a check mark once chosen.
private struct ChoiceRow: View {
    let choice: GuideChoice
    let detail: String?
    let isChosen: Bool
    let isWorking: Bool

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Tokens.Spacing.m) {
            if let symbol = choice.symbol {
                Image(systemName: symbol)
                    .foregroundStyle(Tokens.Color.accent)
                    .frame(minWidth: 28)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                Text(choice.title.resolved()).font(.forge(Tokens.Typography.headline))
                if let message = choice.message {
                    Text(message.resolved())
                        .font(.subheadline)
                        .foregroundStyle(Tokens.Color.Text.secondary)
                }
                if let detail {
                    Text(detail)
                        .font(.subheadline)
                        .foregroundStyle(Tokens.Color.Text.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if isWorking {
                ProgressView()
            } else if isChosen {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(Tokens.Color.accent)
                    .accessibilityHidden(true)
            } else if choice.opens != nil {
                Image(systemName: "chevron.forward")
                    .foregroundStyle(Tokens.Color.Text.secondary)
                    .accessibilityHidden(true)
            }
        }
        .padding(Tokens.Spacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(minHeight: Tokens.Size.hitTarget)
        .background(Tokens.Color.surface, in: RoundedRectangle(cornerRadius: Tokens.Radius.m))
        .overlay {
            RoundedRectangle(cornerRadius: Tokens.Radius.m)
                .strokeBorder(isChosen ? Color(Tokens.Color.accent) : .clear, lineWidth: 2)
        }
        .contentShape(RoundedRectangle(cornerRadius: Tokens.Radius.m))
        .accessibilityElement(children: .combine)
    }
}
