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
///   follows the scroll. Only a tap plays the selection haptic and centers its chip.
///
/// Put it under the navigation bar with `stickyBar` so it stays as the page scrolls. Where the
/// options are few and short, `tabsPickerStyle()` on a `Picker` is the native choice. A chosen
/// chip is also semibold, and a chosen filter carries a check, so the choice never rests on
/// color alone (`docs/ui-rules.md` rule 42). Each chip is iOS's own `Toggle` in
/// `ChipToggleStyle`, so it keeps the toggle's state and accessibility.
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

    public typealias All = HorizontalMenuAllItem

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
    @State private var taps = 0
    @State private var tapped: ID?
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

    private func chip(_ item: Item) -> some View {
        let isFilter: Bool
        if case .filters = mode { isFilter = true } else { isFilter = false }
        return chip(title: item.title, systemImage: item.systemImage, count: item.count,
                    isChosen: chosen.contains(item.id), showsCheck: isFilter,
                    identifier: item.accessibilityIdentifier) {
            switch mode {
            case .one(let selection):
                tapped = item.id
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

    /// A chip is iOS's own `Toggle`, restyled by `ChipToggleStyle`: on while chosen. With one
    /// selected, turning a chip off does nothing; choosing another moves the selection.
    private func chip(title: Text, systemImage: String?, count: Int?, isChosen: Bool, showsCheck: Bool,
                      identifier: String?, action: @escaping () -> Void) -> some View {
        let isFilter: Bool
        if case .filters = mode { isFilter = true } else { isFilter = false }
        return Toggle(isOn: Binding(get: { isChosen }, set: { on in
            if on != isChosen, on || isFilter {
                taps += 1
                action()
            }
        })) {
            HStack(spacing: Tokens.Spacing.xs) {
                if showsCheck, isChosen {
                    Image(systemName: "checkmark")
                        .font(.caption.weight(.bold))
                        .transition(motion.transition(.opacity.combined(with: .scale)))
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
        }
        .toggleStyle(isFilter ? .chip : .chip(sliding: chips))
        .accessibilityIdentifier(identifier ?? "")
    }
}

/// The first chip of a filter row, chosen while no filter is: choosing it clears them.
public struct HorizontalMenuAllItem {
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
