// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// Secondary navigation under a title: a scrolling row of glass chips, each with an optional
/// symbol and count.
///
/// - **One selected** (`selection: Binding<ID>`): switches what the page shows, like the top
///   menus in Health and Fitness. The highlight slides from chip to chip and the row scrolls
///   the chosen one to the center; pair it with `crossFades(on:)` on the page below.
/// - **Filters** (`selection: Binding<Set<ID>>, all:`): chips that toggle, each chosen one with
///   a check, and All first, chosen while nothing else is; choosing All clears the rest.
/// - **Anchors:** `AnchoredSections` puts it over a long page, where it jumps to a section and
///   follows the scroll.
///
/// Put it under the navigation bar with `stickyBar` so it stays as the page scrolls. Where the
/// options are few and short, `tabsPickerStyle()` on a `Picker` is the native choice. A chosen
/// chip is also semibold, and a chosen filter carries a check, so the choice never rests on
/// color alone (`docs/ui-rules.md` rule 42).
public struct HorizontalMenu<ID: Hashable & Sendable>: View {
    public struct Item: Identifiable {
        public let id: ID
        public let title: Text
        public let systemImage: String?
        public let count: Int?
        public let accessibilityIdentifier: String?

        public init(_ id: ID, title: Text, systemImage: String? = nil, count: Int? = nil,
                    accessibilityIdentifier: String? = nil) {
            self.id = id
            self.title = title
            self.systemImage = systemImage
            self.count = count
            self.accessibilityIdentifier = accessibilityIdentifier
        }
    }

    /// The first chip of a filter row, chosen while no filter is: choosing it clears them.
    public struct All {
        public let title: Text
        public let systemImage: String?
        public let count: Int?
        public let accessibilityIdentifier: String?

        public init(title: Text, systemImage: String? = nil, count: Int? = nil, accessibilityIdentifier: String? = nil) {
            self.title = title
            self.systemImage = systemImage
            self.count = count
            self.accessibilityIdentifier = accessibilityIdentifier
        }
    }

    private enum Mode {
        case one(Binding<ID>)
        case filters(Binding<Set<ID>>, all: All)
    }

    private enum ChipID: Hashable {
        case all
        case item(ID)
    }

    private let items: [Item]
    private let mode: Mode
    @Namespace private var chips
    @Environment(\.forgeMotion) private var motion

    /// One chip selected at a time.
    public init(_ items: [Item], selection: Binding<ID>) {
        self.items = items
        mode = .one(selection)
    }

    /// Filters: any number chosen, with All first.
    public init(_ items: [Item], selection: Binding<Set<ID>>, all: All) {
        self.items = items
        mode = .filters(selection, all: all)
    }

    private var chosen: Set<ID> {
        switch mode {
        case .one(let selection): [selection.wrappedValue]
        case .filters(let selection, _): selection.wrappedValue
        }
    }

    public var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                GlassEffectContainer {
                    HStack(spacing: Tokens.Spacing.s) {
                        if case .filters(let selection, let all) = mode {
                            chip(title: all.title, systemImage: all.systemImage, count: all.count,
                                 isChosen: selection.wrappedValue.isEmpty, showsCheck: false,
                                 identifier: all.accessibilityIdentifier) {
                                selection.wrappedValue.removeAll()
                            }
                            .id(ChipID.all)
                        }
                        ForEach(items) { item in
                            chip(item).id(ChipID.item(item.id))
                        }
                    }
                    .padding(.horizontal, Tokens.Spacing.l)
                    .padding(.vertical, Tokens.Spacing.xs)
                }
            }
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
            .onChange(of: chosen) { _, new in
                guard case .one = mode, let id = new.first else { return }
                withAnimation(motion.resolve(.forge())) { proxy.scrollTo(ChipID.item(id), anchor: .center) }
            }
        }
        .paced(.forge(), value: chosen)
        .sensoryFeedback(.selection, trigger: chosen)
    }

    private func chip(_ item: Item) -> some View {
        let isChosen = chosen.contains(item.id)
        let showsCheck: Bool
        if case .filters = mode { showsCheck = true } else { showsCheck = false }
        return chip(title: item.title, systemImage: item.systemImage, count: item.count, isChosen: isChosen,
                    showsCheck: showsCheck, identifier: item.accessibilityIdentifier) {
            switch mode {
            case .one(let selection):
                selection.wrappedValue = item.id
            case .filters(let selection, _):
                if selection.wrappedValue.contains(item.id) {
                    selection.wrappedValue.remove(item.id)
                } else {
                    selection.wrappedValue.insert(item.id)
                }
            }
        }
    }

    private func chip(title: Text, systemImage: String?, count: Int?, isChosen: Bool, showsCheck: Bool,
                      identifier: String?, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: Tokens.Spacing.xs) {
                if showsCheck, isChosen {
                    Image(systemName: "checkmark")
                        .font(.caption.weight(.bold))
                        .transition(.opacity.combined(with: .scale))
                } else if let symbol = systemImage {
                    Image(systemName: symbol)
                }
                title
                if let count {
                    Text(count, format: .number)
                        .textRole(.number)
                        .monospacedDigit()
                        .foregroundStyle(isChosen ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
                        .contentTransition(.numericText(value: Double(count)))
                }
            }
            .textRole(.button)
            .font(.subheadline.weight(isChosen ? .semibold : .regular))
            .lineLimit(1)
            .padding(.horizontal, Tokens.Spacing.m)
            .padding(.vertical, Tokens.Spacing.s)
            .frame(minHeight: Tokens.Size.hitTarget)
            .background { highlight(isChosen) }
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .foregroundStyle(isChosen ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
        .glassEffect(.regular.interactive(), in: .capsule)
        .accessibilityAddTraits(isChosen ? [.isSelected, .isButton] : .isButton)
        .accessibilityIdentifier(identifier ?? "")
    }

    /// The chosen chip's tinted capsule. With one selected it's one capsule that slides from chip
    /// to chip (`matchedGeometryEffect`, at the kit's pace); filters each have their own.
    @ViewBuilder private func highlight(_ isChosen: Bool) -> some View {
        if isChosen {
            switch mode {
            case .one:
                Capsule()
                    .fill(.tint.opacity(0.18))
                    .matchedGeometryEffect(id: "highlight", in: chips)
            case .filters:
                Capsule()
                    .fill(.tint.opacity(0.18))
                    .transition(.opacity)
            }
        }
    }
}

#Preview("Horizontal menu") {
    @Previewable @State var selection = "all"
    NavigationStack {
        List(0..<30) { Text(verbatim: "Row \($0)") }
            .navigationTitle(Text(verbatim: "Library"))
            .stickyBar {
                HorizontalMenu([
                    .init("all", title: Text(verbatim: "All"), count: 128),
                    .init("models", title: Text(verbatim: "Models"), systemImage: "cube", count: 84),
                    .init("prints", title: Text(verbatim: "Prints"), systemImage: "printer", count: 31),
                    .init("captures", title: Text(verbatim: "Captures"), systemImage: "camera.viewfinder", count: 13),
                ], selection: $selection)
            }
    }
}

#Preview("Filters") {
    @Previewable @State var filters: Set<String> = ["pla"]
    HorizontalMenu([
        .init("pla", title: Text(verbatim: "PLA"), count: 42),
        .init("petg", title: Text(verbatim: "PETG"), count: 17),
        .init("tpu", title: Text(verbatim: "TPU"), count: 4),
    ], selection: $filters, all: .init(title: Text(verbatim: "All"), count: 63))
}
