// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// A question's answers as cards: each a full-color tile, a title and a line, with a check
/// circle that fills when it's chosen, so the choice never rests on color alone (rules 36 and
/// 42). One answer or several. Onboarding asks "What do you want to do?" with it, and the
/// answers decide which steps follow.
public struct ChoiceList<ID: Hashable & Sendable>: View {
    public struct Choice: Identifiable {
        public let id: ID
        public let title: Text
        public let detail: Text?
        public let systemImage: String
        public let color: Color

        public init(_ id: ID, title: Text, detail: Text? = nil, systemImage: String, color: Color) {
            self.id = id
            self.title = title
            self.detail = detail
            self.systemImage = systemImage
            self.color = color
        }
    }

    private enum Mode {
        case one(Binding<ID?>)
        case several(Binding<Set<ID>>)
    }

    private let choices: [Choice]
    private let mode: Mode

    /// Several answers: each card toggles.
    public init(_ choices: [Choice], selection: Binding<Set<ID>>) {
        self.choices = choices
        mode = .several(selection)
    }

    /// One answer: choosing a card clears the others.
    public init(_ choices: [Choice], selection: Binding<ID?>) {
        self.choices = choices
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
            ForEach(choices) { choice in
                card(choice, isChosen: chosen.contains(choice.id))
            }
        }
        .paced(.forge(duration: Tokens.Motion.Duration.quick), value: chosen)
        .sensoryFeedback(.selection, trigger: chosen)
    }

    private func card(_ choice: Choice, isChosen: Bool) -> some View {
        Button { toggle(choice.id) } label: {
            HStack(spacing: Tokens.Spacing.m) {
                IconTile(systemImage: choice.systemImage, color: choice.color)
                VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                    choice.title.textRole(.header).font(.headline)
                    if let detail = choice.detail {
                        detail.textRole(.body).font(.subheadline).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: isChosen ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(isChosen ? AnyShapeStyle(.tint) : AnyShapeStyle(.tertiary))
                    .contentTransition(.symbolEffect(.replace))
                    .accessibilityHidden(true)
            }
            .padding(Tokens.Spacing.m)
            .frame(minHeight: Tokens.Size.hitTarget)
            .background(Backdrop.groupedSurface, in: .rect(cornerRadius: Tokens.Radius.l))
            .overlay {
                RoundedRectangle(cornerRadius: Tokens.Radius.l)
                    .strokeBorder(.tint, lineWidth: isChosen ? 2 : 0)
            }
            .contentShape(.rect(cornerRadius: Tokens.Radius.l))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isChosen ? [.isButton, .isSelected] : .isButton)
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

#Preview("Choices") {
    @Previewable @State var chosen: Set<String> = ["print"]
    ChoiceList([
        .init("print", title: Text(verbatim: "Print"), detail: Text(verbatim: "Send models to my printer."),
              systemImage: "printer.fill", color: .orange),
        .init("scan", title: Text(verbatim: "Scan"), detail: Text(verbatim: "Turn objects into models."),
              systemImage: "camera.viewfinder", color: .blue),
    ], selection: $chosen)
    .padding()
}
