// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// A welcome or setup in steps: pages of What's New's parts (hero, title, features, a note)
/// that page sideways, with a progress row at the top, Back as an icon circle and Next at the
/// bottom, and Done on the last page (`docs/ui-rules.md` rules 17, 18, 24 and 26).
///
/// - A page that asks something keeps Next gray until it's answered (`canContinue`), and can
///   offer Skip, so every setup step can wait for later (forge D-36).
/// - The pages can change while it's open: a choice on one page can add or drop the pages after
///   it, which is how an onboarding branches. The position is the caller's, by page id.
/// - `extra` draws a page's own content under its features, such as the choices of a question.
/// - Swiping pages is the system's paging scroll; Back and Next move with the kit's motion, at
///   once with Reduce Motion (rule 39). Each page's parts rise in once, the first time it shows.
public struct WelcomePager<Extra: View>: View {
    public struct Page: Identifiable {
        public let id: String
        public let hero: WhatsNewSheet.Hero?
        public let title: Text
        public let message: Text?
        public let features: [WhatsNewSheet.Feature]
        public let note: WhatsNewSheet.Note?
        /// False keeps Next gray until the page's question is answered (rule 17).
        public let canContinue: Bool
        /// Shows Skip under Next: a step people can leave for later.
        public let isSkippable: Bool

        public init(id: String, hero: WhatsNewSheet.Hero? = nil, title: Text, message: Text? = nil,
                    features: [WhatsNewSheet.Feature] = [], note: WhatsNewSheet.Note? = nil,
                    canContinue: Bool = true, isSkippable: Bool = false) {
            self.id = id
            self.hero = hero
            self.title = title
            self.message = message
            self.features = features
            self.note = note
            self.canContinue = canContinue
            self.isSkippable = isSkippable
        }
    }

    private let pages: [Page]
    @Binding private var position: String?
    private let backTitle: Text
    private let nextTitle: Text
    private let doneTitle: Text
    private let skipTitle: Text?
    private let onDone: () -> Void
    private let extra: (String) -> Extra

    @State private var seen: Set<String> = []
    @Environment(\.forgeMotion) private var motion

    /// - Parameters:
    ///   - position: the id of the page showing; nil is the first.
    ///   - backTitle: Back's accessibility label; it shows as a chevron in a circle (rule 18).
    ///   - skipTitle: the words for Skip, on pages that are skippable.
    public init(pages: [Page], position: Binding<String?>, backTitle: Text, nextTitle: Text, doneTitle: Text,
                skipTitle: Text? = nil, onDone: @escaping () -> Void, @ViewBuilder extra: @escaping (String) -> Extra) {
        self.pages = pages
        _position = position
        self.backTitle = backTitle
        self.nextTitle = nextTitle
        self.doneTitle = doneTitle
        self.skipTitle = skipTitle
        self.onDone = onDone
        self.extra = extra
    }

    private var index: Int { pages.firstIndex { $0.id == position } ?? 0 }
    private var current: Page? { pages.indices.contains(index) ? pages[index] : nil }
    private var isLast: Bool { index >= pages.count - 1 }

    public var body: some View {
        VStack(spacing: 0) {
            StepProgress(count: pages.count, index: index)
                .padding(.horizontal, Tokens.Spacing.xl)
                .padding(.top, Tokens.Spacing.l)
            ScrollView(.horizontal) {
                LazyHStack(spacing: 0) {
                    ForEach(pages) { page in
                        pageView(page)
                            .containerRelativeFrame(.horizontal)
                            .accessibilityHidden(page.id != current?.id)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $position)
            .scrollIndicators(.hidden)
            // A question has to be answered (or skipped) before the next page.
            .scrollDisabled(current?.canContinue == false)
        }
        .safeAreaBar(edge: .bottom) { buttons }
        .onAppear {
            if position == nil { position = pages.first?.id }
            if let id = position { seen.insert(id) }
        }
        .onChange(of: position) { _, id in if let id { seen.insert(id) } }
    }

    private func pageView(_ page: Page) -> some View {
        let shown = seen.contains(page.id)
        return ScrollView {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xl) {
                FlowHeader(hero: page.hero, title: page.title, subtitle: page.message)
                    .padding(.top, Tokens.Spacing.xl)
                ForEach(Array(page.features.enumerated()), id: \.element.id) { order, feature in
                    FeatureRow(feature: feature, openTitle: nil)
                        .revealed(shown, order: order)
                }
                extra(page.id)
                    .revealed(shown, order: page.features.count)
                if let note = page.note {
                    NoteRow(note: note)
                        .revealed(shown, order: page.features.count + 1)
                }
            }
            .padding(.horizontal, Tokens.Spacing.xl)
            .padding(.bottom, Tokens.Spacing.l)
            .frame(maxWidth: WhatsNewSheet.readableWidth)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private var buttons: some View {
        VStack(spacing: Tokens.Spacing.xs) {
            HStack(spacing: Tokens.Spacing.m) {
                if index > 0 {
                    Button { move(by: -1) } label: {
                        Label { backTitle } icon: { Image(systemName: "chevron.backward") }
                            .labelStyle(.iconOnly)
                            .frame(minWidth: Tokens.Size.hitTarget, minHeight: Tokens.Size.hitTarget)
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .keyboardShortcut(.leftArrow, modifiers: [])
                    .transition(.opacity)
                }
                Button { isLast ? onDone() : move(by: 1) } label: {
                    (isLast ? doneTitle : nextTitle).textRole(.button)
                }
                .actionButton(.primary, fillsWidth: true)
                .disabled(current?.canContinue == false)
                .keyboardShortcut(.defaultAction)
            }
            if let skipTitle, current?.isSkippable == true, !isLast {
                Button { move(by: 1) } label: { skipTitle.textRole(.button).frame(maxWidth: .infinity) }
                    .buttonStyle(.borderless)
                    .controlSize(.large)
                    .frame(minHeight: Tokens.Size.hitTarget)
                    .transition(.opacity)
            }
        }
        .padding(.horizontal, Tokens.Spacing.xl)
        .padding(.bottom, Tokens.Spacing.l)
        .frame(maxWidth: WhatsNewSheet.readableWidth)
        .paced(.forge(), value: index)
        .paced(.forge(), value: current?.isSkippable)
    }

    private func move(by step: Int) {
        let target = min(max(index + step, 0), pages.count - 1)
        withAnimation(motion.resolve(.forge(duration: Tokens.Motion.Duration.slow))) {
            position = pages[target].id
        }
    }
}

public extension WelcomePager where Extra == EmptyView {
    init(pages: [Page], position: Binding<String?>, backTitle: Text, nextTitle: Text, doneTitle: Text,
         skipTitle: Text? = nil, onDone: @escaping () -> Void) {
        self.init(pages: pages, position: position, backTitle: backTitle, nextTitle: nextTitle, doneTitle: doneTitle,
                  skipTitle: skipTitle, onDone: onDone) { _ in EmptyView() }
    }
}

/// How far through the steps: iOS's own `ProgressView` in `StepsProgressViewStyle`, a capsule
/// per step filled up to this one, with "2 of 4" beside them so the count never rests on color
/// alone (rule 42).
struct StepProgress: View {
    let count: Int
    let index: Int

    var body: some View {
        ProgressView(value: Double(index + 1), total: Double(max(count, 1))) {
            Text("Step \(index + 1) of \(count)", bundle: .module, comment: "Welcome pager: the progress row, for VoiceOver")
        } currentValueLabel: {
            Text("\(index + 1) of \(count)", bundle: .module, comment: "Welcome pager: which step this is, beside the progress row")
        }
        .progressViewStyle(StepsProgressViewStyle(count: count))
        .paced(.forge(), value: index)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Step \(index + 1) of \(count)", bundle: .module,
                                 comment: "Welcome pager: the progress row, for VoiceOver"))
    }
}

/// A progress view as steps: one capsule per step, the done ones in the tint, and the current
/// value label beside them. The label isn't drawn; it's there for VoiceOver.
private struct StepsProgressViewStyle: ProgressViewStyle {
    let count: Int

    func makeBody(configuration: Configuration) -> some View {
        let filled = Int(((configuration.fractionCompleted ?? 0) * Double(count)).rounded())
        HStack(spacing: Tokens.Spacing.s) {
            HStack(spacing: Tokens.Spacing.xs) {
                ForEach(0..<count, id: \.self) { step in
                    Capsule()
                        .fill(step < filled ? AnyShapeStyle(.tint) : AnyShapeStyle(.quaternary))
                        .frame(height: Tokens.Spacing.xs)
                }
            }
            configuration.currentValueLabel
                .textRole(.number)
                .font(.footnote.monospacedDigit())
                .foregroundStyle(.secondary)
        }
    }
}

#Preview("Welcome pager") {
    @Previewable @State var position: String?
    WelcomePager(pages: [
        .init(id: "welcome", hero: .init(systemImage: "printer.fill", color: .orange), title: Text(verbatim: "Welcome"),
              message: Text(verbatim: "Print, scan and make parts.")),
        .init(id: "printer", hero: .init(systemImage: "wifi", color: .blue), title: Text(verbatim: "Your Printer"),
              isSkippable: true),
        .init(id: "privacy", hero: .init(systemImage: "hand.raised.fill", color: .indigo), title: Text(verbatim: "Private"),
              note: .init(Text(verbatim: "Everything stays on this iPhone."), systemImage: "lock.fill")),
    ], position: $position, backTitle: Text(verbatim: "Back"), nextTitle: Text(verbatim: "Next"),
                 doneTitle: Text(verbatim: "Get Started"), skipTitle: Text(verbatim: "Skip")) {}
}
