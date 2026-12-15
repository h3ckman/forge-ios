// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// Foundations › Art: the generated art personal touches wear, by category, with the seed and
/// color to play with. Every picture is drawn on the device from its recipe (motif, seed,
/// color), so the same recipe gives the same picture everywhere; nothing is an asset and none of
/// it is anyone else's. Tap a picture to feature it; the series shows the pictures Shuffle walks
/// through, and the color row shows one picture in every color.
struct ArtFoundationPage: View {
    @State private var seed: UInt64 = 42
    @State private var color: IdentityColor = .teal
    @State private var featured: ArtMotif = .gyroid
    @State private var category: ArtCategory?
    @State private var shuffles = 0
    @Environment(\.horizontalSizeClass) private var sizeClass
    @ScaledMetric(relativeTo: .body) private var tileWidth = 200.0
    @ScaledMetric(relativeTo: .body) private var stripTile = 120.0

    private var recipe: ArtRecipe { ArtRecipe(motif: featured, seed: seed, color: color) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxl) {
                Text("A printer's hero can be art drawn from a seed: infill, the machines, wireframes, a tabletop and plain patterns, all ours. The same recipe draws the same picture on every device, so a printer keeps its image.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                featuredBlock
                controls

                section(Text("The Series"), note: Text("The pictures Shuffle walks through from this seed, in order, the same everywhere.")) {
                    strip(Array(sequence(first: seed) { Self.next($0) }.prefix(8))) { next in
                        ArtRecipe(motif: featured, seed: next, color: color)
                    } label: { Text(verbatim: "#\($0)") } action: { seed = $0 }
                }

                section(Text("In Every Color"), note: Text("One picture in each of the twelve colors. They're iOS's own, so they follow Light, Dark and Increased Contrast.")) {
                    strip(IdentityColor.allCases) { ArtRecipe(motif: featured, seed: seed, color: $0) }
                        label: { Text($0.name) } action: { color = $0 }
                }

                ForEach(ArtCategory.allCases.filter { category == nil || $0 == category }) { category in
                    section(Text(category.name), note: Text(category.summary), systemImage: category.systemImage) {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: tileWidth), spacing: Tokens.Spacing.m)],
                                  spacing: Tokens.Spacing.m) {
                            ForEach(category.motifs) { motif in
                                Button { withAnimation(.smooth) { featured = motif } } label: {
                                    tile(ArtRecipe(motif: motif, seed: seed, color: color), name: Text(motif.name),
                                         selected: motif == featured)
                                }
                                .buttonStyle(.plain)
                                .accessibilityAddTraits(motif == featured ? .isSelected : [])
                                .accessibilityIdentifier("foundations.art.\(motif.rawValue)")
                            }
                        }
                    }
                }
            }
            .padding(Tokens.Spacing.l)
            .frame(maxWidth: 1100)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle("Art")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu("Category", systemImage: "line.3.horizontal.decrease") {
                    Picker("Category", selection: $category) {
                        Text("All Categories").tag(ArtCategory?.none)
                        ForEach(ArtCategory.allCases) { category in
                            Label { Text(category.name) } icon: { Image(systemName: category.systemImage) }
                                .tag(ArtCategory?.some(category))
                        }
                    }
                }
            }
        }
    }

    // MARK: Featured

    private var featuredBlock: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            GeneratedArt(recipe, label: Text("\(Text(featured.name)), \(Text(color.name)), seed \(seed)"))
                .aspectRatio(sizeClass == .compact ? 1.4 : 2.4, contentMode: .fit)
                .clipShape(.rect(cornerRadius: Tokens.Radius.xl))
                .overlay(alignment: .bottomLeading) {
                    IdentityBadge(color: color, symbol: featured.category.systemImage, size: .large)
                        .padding(Tokens.Spacing.l)
                }
                .animation(.smooth, value: recipe)
            HStack(alignment: .firstTextBaseline) {
                Text(featured.name).font(.title2.bold())
                Text(featured.category.name).foregroundStyle(.secondary)
                Spacer()
                Text(verbatim: "seed \(seed)").font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                    .contentTransition(.numericText(value: Double(seed)))
            }
        }
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Tokens.Spacing.l) { seedControls }
                VStack(alignment: .leading, spacing: Tokens.Spacing.s) { seedControls }
            }
            IdentityColorPicker(selection: $color)
        }
        .padding(Tokens.Spacing.l)
        .background(.background.secondary, in: .rect(cornerRadius: Tokens.Radius.l))
    }

    @ViewBuilder private var seedControls: some View {
        Stepper(value: Binding(get: { Int(seed) }, set: { seed = UInt64(max(0, $0)) }), in: 0...999_999) {
            Label { Text(verbatim: "Seed \(seed)").monospacedDigit() } icon: { Image(systemName: "number") }
        }
        .frame(maxWidth: 260)
        Button {
            shuffles += 1
            withAnimation(.smooth) { seed = Self.next(seed) }
        } label: {
            Label { Text("Shuffle") } icon: { Image(systemName: "die.face.5").symbolEffect(.bounce, value: shuffles) }
        }
        .actionButton(.secondary)
        .sensoryFeedback(.impact(weight: .light), trigger: shuffles)
        Button {
            withAnimation(.smooth) {
                featured = ArtMotif.allCases.randomElement() ?? .gyroid
                color = IdentityColor.allCases.randomElement() ?? .teal
                seed = UInt64.random(in: 0...999_999)
            }
        } label: {
            Label("Surprise Me", systemImage: "sparkles")
        }
        .actionButton(.secondary)
    }

    // MARK: Parts

    private func section<Content: View>(_ title: Text, note: Text, systemImage: String? = nil,
                                        @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                if let systemImage {
                    Label { title } icon: { Image(systemName: systemImage) }.font(.title3.bold())
                } else {
                    title.font(.title3.bold())
                }
                note.font(.subheadline).foregroundStyle(.secondary)
            }
            content()
        }
    }

    private func tile(_ recipe: ArtRecipe, name: Text, selected: Bool) -> some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
            GeneratedArt(recipe)
                .aspectRatio(1.6, contentMode: .fit)
                .clipShape(.rect(cornerRadius: Tokens.Radius.l))
                .overlay {
                    RoundedRectangle(cornerRadius: Tokens.Radius.l)
                        .strokeBorder(selected ? AnyShapeStyle(.tint) : AnyShapeStyle(.clear), lineWidth: 3)
                }
            name.font(.subheadline.weight(selected ? .semibold : .regular))
        }
        .accessibilityElement(children: .combine)
    }

    private func strip<Item: Hashable>(_ items: [Item], recipe: @escaping (Item) -> ArtRecipe,
                                       label: @escaping (Item) -> Text, action: @escaping (Item) -> Void) -> some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: Tokens.Spacing.m) {
                ForEach(items, id: \.self) { item in
                    Button { withAnimation(.smooth) { action(item) } } label: {
                        VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                            GeneratedArt(recipe(item))
                                .frame(width: stripTile, height: stripTile * 0.66)
                                .clipShape(.rect(cornerRadius: Tokens.Radius.m))
                            label(item).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .combine)
                }
            }
            .scrollTargetLayout()
        }
        .scrollIndicators(.hidden)
        .scrollTargetBehavior(.viewAligned)
    }

    /// Shuffle's next seed: the same step as the identity editor's, so the series matches it.
    private static func next(_ seed: UInt64) -> UInt64 {
        var z = seed &+ 0x9E37_79B9_7F4A_7C15
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return (z ^ (z >> 31)) % 1_000_000
    }
}

#Preview {
    NavigationStack { ArtFoundationPage() }
}
