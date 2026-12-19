// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// A category as a tinted tile, as App Store's Browse Categories draws them: art filling the
/// tile, a symbol at the top trailing corner, and the name in bold white at the bottom leading
/// corner. It's a card's label: wrap it in a `NavigationLink(value:)` or `Button` with
/// `.buttonStyle(.card)`, which gives the press, focus and shape (UI-50). Discover, Search and
/// Generators share it, so it takes plain values and its art as a view.
struct CategoryTileView<Art: View>: View {
    private let title: Text
    private let systemImage: String?
    private let art: Art
    @ScaledMetric(relativeTo: .headline) private var height = 96
    @Environment(\.dynamicTypeSize) private var typeSize

    init(title: Text, systemImage: String?, @ViewBuilder art: () -> Art) {
        self.title = title
        self.systemImage = systemImage
        self.art = art()
    }

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            Color.clear.frame(minHeight: height)
            title
                .font(.headline)
                .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                .fixedSize(horizontal: false, vertical: true)
                .padding(Tokens.Spacing.m)
                .frame(maxWidth: .infinity, alignment: .leading)
                // Darkest under the words and fading above them, so the name keeps its contrast
                // over every category's art as it wraps (UI-41).
                .background(alignment: .bottom) {
                    MediaScrim(.bottom, strength: 0.7, fade: Tokens.Spacing.xl)
                        .padding(.top, -Tokens.Spacing.xl)
                }
        }
        .overlay(alignment: .topTrailing) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.title2)
                    .symbolRenderingMode(.hierarchical)
                    .padding(Tokens.Spacing.m)
                    .accessibilityHidden(true)
            }
        }
        // White without a literal color: the primary style of the dark appearance (SWIFTUI-64).
        .foregroundStyle(.primary)
        .environment(\.colorScheme, .dark)
        .background { art.accessibilityHidden(true) }
        .clipShape(ConcentricRectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
    }
}

extension CategoryTileView where Art == GeneratedArt {
    /// A shared category's tile, from its look (`CategoryLook`).
    init(category id: String, title: Text) {
        let look = CategoryLook.look(id)
        self.init(title: title, systemImage: look.systemImage) { GeneratedArt(look.art) }
    }
}

#if DEBUG
#Preview("Category tiles") {
    let ids = ["calibration", "parts", "household", "tools", "gadgets", "toys-and-games", "learning", "art", "hobby", "fashion", "other"]
    ScrollView {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150))]) {
            ForEach(ids, id: \.self) { id in
                Button {} label: { CategoryTileView(category: id, title: Text(verbatim: id.capitalized)) }
                    .buttonStyle(.card)
            }
        }
        .padding()
    }
}

#Preview("Category tiles · dark") {
    let ids = ["calibration", "parts", "household", "tools", "gadgets", "toys-and-games", "learning", "art", "hobby", "fashion", "other"]
    ScrollView {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150))]) {
            ForEach(ids, id: \.self) { id in
                Button {} label: { CategoryTileView(category: id, title: Text(verbatim: id.capitalized)) }
                    .buttonStyle(.card)
            }
        }
        .padding()
    }
    .preferredColorScheme(.dark)
}

#Preview("Category tiles · AX5") {
    ScrollView {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 300))]) {
            ForEach(["toys-and-games", "household", "art"], id: \.self) { id in
                Button {} label: { CategoryTileView(category: id, title: Text(verbatim: id.capitalized)) }
                    .buttonStyle(.card)
            }
        }
        .padding()
    }
    .dynamicTypeSize(.accessibility5)
}
#endif
