// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// Secondary navigation under a title: a scrolling row of glass chips, each with an optional
/// symbol and count.
///
/// Like a `Picker`, it takes its options as content, each a `Label` (or `Text`) with a `.tag`
/// of the selection's type, and `.menuCount(_:)` for a count; an option with no tag is shown
/// but can't be chosen.
///
/// - **One selected** (`selection: Binding<ID>`): switches what the page shows, like the top
///   menus in Health and Fitness. The highlight slides from chip to chip and the row scrolls
///   the chosen one to the center; a row that opens on a chip out of view scrolls it into view.
///   Pair it with `crossFades(on:)` on the page below.
/// - **Filters** (`selection: Binding<Set<ID>>` and `all:`): chips that toggle, each chosen one
///   with a check, and All first, chosen while nothing else is; choosing All clears the rest.
/// - **Anchors:** `AnchoredSections` puts it over a long page, where it jumps to a section and
///   follows the scroll. Only a tap plays the selection haptic and centers its chip.
///
/// Put it under the navigation bar with `stickyBar` so it stays as the page scrolls. Where the
/// options are few and short, `tabsPickerStyle()` on a `Picker` is the native choice. A chosen
/// chip is also semibold, and a chosen filter carries a check, so the choice never rests on
/// color alone (`docs/conventions/ui.md` rule 42). Each chip is iOS's own `Toggle` in
/// `ChipToggleStyle`, so it keeps the toggle's state and accessibility.
public struct HorizontalMenu<ID: Hashable & Sendable, Content: View, All: View>: View {
    private enum Mode {
        case one(Binding<ID>)
        case filters(Binding<Set<ID>>)
    }

    private enum ChipID: Hashable {
        case all
        case item(ID)
    }

    private let content: Content
    private let all: All
    private let mode: Mode
    @Namespace private var chips
    @State private var taps = 0
    @State private var tapped: ID?
    @Environment(\.forgeMotion) private var motion

    /// One chip selected at a time.
    public init(selection: Binding<ID>, @ViewBuilder content: () -> Content) where All == EmptyView {
        self.content = content()
        all = EmptyView()
        mode = .one(selection)
    }

    /// Filters: any number chosen, with the `all` chip first.
    public init(selection: Binding<Set<ID>>, @ViewBuilder content: () -> Content, @ViewBuilder all: () -> All) {
        self.content = content()
        self.all = all()
        mode = .filters(selection)
    }

    private var isFilter: Bool {
        if case .filters = mode { true } else { false }
    }

    private var chosen: Set<ID> {
        switch mode {
        case .one(let selection): [selection.wrappedValue]
        case .filters(let selection): selection.wrappedValue
        }
    }

    public var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                GlassEffectContainer {
                    HStack(spacing: Tokens.Spacing.s) {
                        if case .filters(let selection) = mode {
                            Group(subviews: all) { items in
                                if let item = items.first {
                                    chip(item, isChosen: selection.wrappedValue.isEmpty, showsCheck: false) {
                                        selection.wrappedValue.removeAll()
                                    }
                                    .id(ChipID.all)
                                }
                            }
                        }
                        ForEach(subviews: content) { item in
                            if let id = item.containerValues.tag(for: ID.self) {
                                chip(item, isChosen: chosen.contains(id), showsCheck: isFilter) { choose(id) }
                                    .id(ChipID.item(id))
                            } else {
                                chip(item, isChosen: false, showsCheck: false, action: nil)
                            }
                        }
                    }
                    .padding(.horizontal, Tokens.Spacing.l)
                    .padding(.vertical, Tokens.Spacing.xs)
                }
            }
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
            .onAppear {
                // Opened on a chip further along: bring it into view, at once. A chip already in
                // view stays where it is.
                guard case .one(let selection) = mode else { return }
                proxy.scrollTo(ChipID.item(selection.wrappedValue), anchor: nil)
            }
            .onChange(of: chosen) { _, new in
                guard case .one = mode, let id = new.first else { return }
                // A tapped chip comes to the center; one chosen from outside, such as by
                // `AnchoredSections` following the scroll, is only kept in view.
                let wasTapped = id == tapped
                tapped = nil
                withAnimation(motion.resolveMovement(.forge())) {
                    proxy.scrollTo(ChipID.item(id), anchor: wasTapped ? .center : nil)
                }
            }
        }
        .paced(.forge(), value: chosen)
        .sensoryFeedback(.selection, trigger: taps)
    }

    private func choose(_ id: ID) {
        switch mode {
        case .one(let selection):
            tapped = id
            selection.wrappedValue = id
            // A tap the selection didn't take leaves nothing to center later.
            if selection.wrappedValue != id { tapped = nil }
        case .filters(let selection):
            if selection.wrappedValue.contains(id) {
                selection.wrappedValue.remove(id)
            } else {
                selection.wrappedValue.insert(id)
            }
        }
    }

    /// A chip is iOS's own `Toggle`, restyled by `ChipToggleStyle`: on while chosen. With one
    /// selected, turning a chip off does nothing; choosing another moves the selection.
    private func chip(_ item: Subview, isChosen: Bool, showsCheck: Bool, action: (() -> Void)?) -> some View {
        let isFilter = isFilter
        let checked = showsCheck && isChosen
        let count = item.containerValues.menuCount
        return Toggle(isOn: Binding(get: { isChosen }, set: { on in
            if let action, on != isChosen, on || isFilter {
                taps += 1
                action()
            }
        })) {
            HStack(spacing: Tokens.Spacing.xs) {
                if checked {
                    Image(systemName: "checkmark")
                        .font(.caption.weight(.bold))
                        .transition(motion.transition(.opacity.combined(with: .scale)))
                }
                item.labelStyle(ChipLabelStyle(showsIcon: !checked))
                if let count {
                    Text(count, format: .number)
                        .textRole(.number)
                        .monospacedDigit()
                        .foregroundStyle(isChosen ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
                        .contentTransition(.numericText(value: Double(count)))
                }
            }
        }
        .toggleStyle(isFilter ? .chip : .chip(sliding: chips))
        .modifier(ChipRole(readsAsToggle: isFilter && action != nil, isChoosable: action != nil))
    }
}

/// What a chip is to VoiceOver, Voice Control and Switch Control. A filter is the toggle it is.
/// One choice among several is a button marked selected, as a segmented control's segments
/// read, since turning the chosen one off does nothing. An option with no tag is only text.
/// Fixed for a chip's life, so the branch never changes its identity.
private struct ChipRole: ViewModifier {
    let readsAsToggle: Bool
    let isChoosable: Bool

    func body(content: Content) -> some View {
        if readsAsToggle {
            content
        } else {
            content
                .accessibilityRemoveTraits(isChoosable ? .isToggle : [.isToggle, .isButton])
                .accessibilityAddTraits(isChoosable ? [] : .isStaticText)
                .accessibilityValue(Text(verbatim: ""))
                .accessibilityRespondsToUserInteraction(isChoosable)
        }
    }
}

/// A chip's symbol and words, the symbol giving way to the filter's check while it's chosen.
private struct ChipLabelStyle: LabelStyle {
    let showsIcon: Bool

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: Tokens.Spacing.xs) {
            if showsIcon { configuration.icon }
            configuration.title
        }
    }
}

extension ContainerValues {
    @Entry var menuCount: Int? = nil
}

public extension View {
    /// The count a `HorizontalMenu` chip shows after its words; it rolls as it changes.
    func menuCount(_ count: Int?) -> some View {
        containerValue(\.menuCount, count)
    }
}

#Preview("Horizontal menu") {
    @Previewable @State var selection = "all"
    NavigationStack {
        List(0..<30) { Text(verbatim: "Row \($0)") }
            .navigationTitle(Text(verbatim: "Library"))
            .stickyBar {
                HorizontalMenu(selection: $selection) {
                    Text(verbatim: "All").tag("all").menuCount(128)
                    Label { Text(verbatim: "Models") } icon: { Image(systemName: "cube") }.tag("models").menuCount(84)
                    Label { Text(verbatim: "Prints") } icon: { Image(systemName: "printer") }.tag("prints").menuCount(31)
                    Label { Text(verbatim: "Captures") } icon: { Image(systemName: "camera.viewfinder") }
                        .tag("captures").menuCount(13)
                }
            }
    }
}

#Preview("Filters") {
    @Previewable @State var filters: Set<String> = ["pla"]
    HorizontalMenu(selection: $filters) {
        Text(verbatim: "PLA").tag("pla").menuCount(42)
        Text(verbatim: "PETG").tag("petg").menuCount(17)
        Text(verbatim: "TPU").tag("tpu").menuCount(4)
    } all: {
        Text(verbatim: "All").menuCount(63)
    }
}
