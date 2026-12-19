// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// A question's answers as cards: each a full-color tile, a title and a line, with a check
/// circle that fills when it's chosen, so the choice never rests on color alone (rules 36 and
/// 42). One answer or several. Onboarding asks "What do you want to do?" with it, and the
/// answers decide which steps follow.
///
/// Like a `Picker`, it takes the answers as content, each a `ChoiceLabel` (or any `Label`) with
/// a `.tag` of the selection's type; an answer with no tag is shown but can't be chosen.
public struct ChoiceList<ID: Hashable & Sendable, Content: View>: View {
    private enum Mode {
        case one(Binding<ID?>)
        case several(Binding<Set<ID>>)
    }

    private let content: Content
    private let mode: Mode

    /// Several answers: each card toggles.
    public init(selection: Binding<Set<ID>>, @ViewBuilder content: () -> Content) {
        self.content = content()
        mode = .several(selection)
    }

    /// One answer: choosing a card clears the others.
    public init(selection: Binding<ID?>, @ViewBuilder content: () -> Content) {
        self.content = content()
        mode = .one(selection)
    }

    private var chosen: Set<ID> {
        switch mode {
        case .one(let selection): selection.wrappedValue.map { [$0] } ?? []
        case .several(let selection): selection.wrappedValue
        }
    }

    public var body: some View {
        VStack(spacing: Tokens.Spacing.s) {
            ForEach(subviews: content) { answer in
                let id = answer.containerValues.tag(for: ID.self)
                card(answer, id: id, isChosen: id.map(chosen.contains) ?? false)
            }
        }
        .paced(.forge(duration: Tokens.Motion.Duration.quick), value: chosen)
        .sensoryFeedback(.selection, trigger: chosen)
    }

    /// Each answer is iOS's own `Toggle`, drawn as a card by `ChoiceCardToggleStyle`. With one
    /// answer, turning the chosen card off does nothing; choosing another moves the answer.
    private func card(_ answer: Subview, id: ID?, isChosen: Bool) -> some View {
        let isSeveral: Bool
        if case .several = mode { isSeveral = true } else { isSeveral = false }
        return Toggle(isOn: Binding(get: { isChosen }, set: { on in
            if let id, on != isChosen, on || isSeveral { toggle(id) }
        })) {
            answer
        }
        .toggleStyle(ChoiceCardToggleStyle(readsAsToggle: isSeveral))
    }

    private func toggle(_ id: ID) {
        switch mode {
        case .one(let selection):
            selection.wrappedValue = id
        case .several(let selection):
            if selection.wrappedValue.contains(id) {
                selection.wrappedValue.remove(id)
            } else {
                selection.wrappedValue.insert(id)
            }
        }
    }
}

/// An answer in a `ChoiceList`: a full-color tile, a title and a line under it.
public struct ChoiceLabel: View {
    private let title: Text
    private let detail: Text?
    private let systemImage: String
    private let color: Color

    public init(_ title: Text, detail: Text? = nil, systemImage: String, color: Color) {
        self.title = title
        self.detail = detail
        self.systemImage = systemImage
        self.color = color
    }

    public var body: some View {
        Label {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                title.textRole(.header).font(.headline)
                if let detail {
                    detail.textRole(.body).font(.subheadline).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        } icon: {
            IconTile(systemImage: systemImage, color: color)
        }
    }
}

/// An answer card: the label's tile and words, and a check circle that fills while it's on, on
/// the kit's card surface (`cardBackground`) with a tinted border, so the choice never rests on
/// color alone (rule 42).
private struct ChoiceCardToggleStyle: ToggleStyle {
    /// Several answers read as toggles to VoiceOver; one answer reads as a selected button.
    let readsAsToggle: Bool

    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            HStack(spacing: Tokens.Spacing.m) {
                configuration.label
                    .labelStyle(ChoiceLabelStyle())
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: configuration.isOn ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(configuration.isOn ? AnyShapeStyle(.tint) : AnyShapeStyle(.tertiary))
                    .contentTransition(.symbolEffect(.replace))
                    .accessibilityHidden(true)
            }
            .padding(Tokens.Spacing.m)
            .frame(minHeight: Tokens.Size.hitTarget)
            .cardBackground(cornerRadius: Tokens.Radius.l)
            .overlay {
                RoundedRectangle(cornerRadius: Tokens.Radius.l)
                    .strokeBorder(.tint, lineWidth: configuration.isOn ? 2 : 0)
            }
            .contentShape(.rect(cornerRadius: Tokens.Radius.l))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .modifier(ChoiceTraits(isOn: configuration.isOn, readsAsToggle: readsAsToggle))
    }
}

/// The tile beside the title and its line.
private struct ChoiceLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: Tokens.Spacing.m) {
            configuration.icon
            configuration.title
        }
    }
}

#Preview("Choices") {
    @Previewable @State var chosen: Set<String> = ["print"]
    ChoiceList(selection: $chosen) {
        ChoiceLabel(Text(verbatim: "Print"), detail: Text(verbatim: "Send models to my printer."),
                    systemImage: "printer.fill", color: .orange)
            .tag("print")
        ChoiceLabel(Text(verbatim: "Scan"), detail: Text(verbatim: "Turn objects into models."),
                    systemImage: "camera.viewfinder", color: .blue)
            .tag("scan")
    }
    .padding()
}

/// Several choices read as toggles; one choice among several reads as selected.
private struct ChoiceTraits: ViewModifier {
    let isOn: Bool
    let readsAsToggle: Bool

    func body(content: Content) -> some View {
        if readsAsToggle { content.toggleTraits(isOn: isOn) } else { content.accessibilityAddTraits(isOn ? .isSelected : []) }
    }
}
