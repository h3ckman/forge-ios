// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// Secondary navigation under a title: a scrolling row of glass chips, one selected, each with
/// an optional symbol and count. It switches what the page shows, like the top menus in
/// Health and Fitness. Put it under the navigation bar with `stickyBar` so it stays as the
/// page scrolls. Where the options are few and short, `tabsPickerStyle()` on a `Picker` is the
/// native choice.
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

    private let items: [Item]
    @Binding private var selection: ID
    @Namespace private var chips
    @Environment(\.tintColor) private var tintColor

    public init(_ items: [Item], selection: Binding<ID>) {
        self.items = items
        _selection = selection
    }

    public var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                GlassEffectContainer {
                    HStack(spacing: Tokens.Spacing.s) {
                        ForEach(items) { item in
                            chip(item).id(item.id)
                        }
                    }
                    .padding(.horizontal, Tokens.Spacing.l)
                    .padding(.vertical, Tokens.Spacing.xs)
                }
            }
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
            .onChange(of: selection) { _, new in
                withAnimation(.forge()) { proxy.scrollTo(new, anchor: .center) }
            }
        }
        .paced(.forge(), value: selection)
        .sensoryFeedback(.selection, trigger: selection)
    }

    private func chip(_ item: Item) -> some View {
        let selected = item.id == selection
        return Button {
            selection = item.id
        } label: {
            HStack(spacing: Tokens.Spacing.xs) {
                if let symbol = item.systemImage { Image(systemName: symbol) }
                item.title
                if let count = item.count {
                    Text(count, format: .number)
                        .textRole(.number)
                        .monospacedDigit()
                        .foregroundStyle(selected ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
                }
            }
            .textRole(.button)
            .font(.subheadline.weight(selected ? .semibold : .regular))
            .lineLimit(1)
            .padding(.horizontal, Tokens.Spacing.m)
            .padding(.vertical, Tokens.Spacing.s)
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .foregroundStyle(selected ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
        .glassEffect(selected ? .regular.tint(tintColor.opacity(0.18)).interactive() : .regular.interactive(), in: .capsule)
        .glassEffectID(item.id, in: chips)
        .accessibilityAddTraits(selected ? [.isSelected, .isButton] : .isButton)
        .accessibilityIdentifier(item.accessibilityIdentifier ?? "")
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
