// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// Generators, on Create's home: Describe It first, then Make a Part (its four shapes, each a generator,
/// on the typing page), then one tile per built generator, each a render of what it makes. A
/// generator shows only when something can open it (`openGenerator`). No See All until there
/// are about eight.
struct GeneratorShelfView: View {
    /// What the shelf shows, in order.
    enum Entry: Identifiable, Hashable {
        case describeIt
        case makeAPart
        case generator(GeneratorShelfItem)

        var id: String {
            switch self {
            case .describeIt: "describe-it"
            case .makeAPart: "make-a-part"
            case .generator(let item): "generator.\(item.id)"
            }
        }

        /// Describe It, Make a Part, then the source's generators when they can be opened.
        static func all(from source: any GeneratorShelfSource, canOpen: Bool) -> [Entry] {
            [.describeIt, .makeAPart] + (canOpen ? source.items.map(Entry.generator) : [])
        }
    }

    /// AI is on, so Describe It can run.
    let aiIsOn: Bool
    let columns: Int
    let margin: CGFloat
    let session: CaptureSession
    let describeIt: () -> Void
    let makeAPart: () -> Void
    @Environment(\.generatorShelf) private var source
    @Environment(\.openGenerator) private var openGenerator
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            SectionHeader(Text("Generators", tableName: "Create", comment: "Create's home: the generators' section"),
                          subtitle: Text("Parts made from a few settings", tableName: "Create", comment: "Create's home: what generators are"))
                .padding(.horizontal, margin)
            Shelf(Entry.all(from: source, canOpen: openGenerator != nil), columns: typeSize.isAccessibilitySize ? 1 : columns,
                  peeks: true) { entry in
                tile(entry)
            }
            .contentMargins(.horizontal, margin, for: .scrollContent)
        }
    }

    @ViewBuilder private func tile(_ entry: Entry) -> some View {
        switch entry {
        case .describeIt:
            Button(action: describeIt) {
                Tile(title: Text("Describe It", tableName: "Create", comment: "Create's home: the AI tile's title"),
                     line: describeLine, marksAI: true) {
                    ZStack {
                        Rectangle().fill(.purple.opacity(0.14))
                        Image(systemName: "sparkles")
                            .font(.system(.largeTitle, weight: .semibold))
                            .imageScale(.large)
                            .foregroundStyle(.purple)
                    }
                }
            }
            .buttonStyle(.card)
            .disabled(!aiIsOn)
            .accessibilityIdentifier("create.describe-it")
        case .makeAPart:
            Button(action: makeAPart) {
                Tile(title: Text("Make a Part", tableName: "Create", comment: "Create's home: the tile for Make a Part's shapes"),
                     line: Text("A spacer, round holder, box with a lid or block, to your sizes", tableName: "Create",
                                comment: "Create's home: what Make a Part makes")) {
                    GeneratedArt(.from(.modeling, seed: 3, color: .blue))
                }
            }
            .buttonStyle(.card)
            .accessibilityIdentifier("create.make-a-part")
        case .generator(let item):
            Button {
                openGenerator?(item.id, session: session)
            } label: {
                Tile(title: Text(verbatim: item.name), line: item.summary.map { Text(verbatim: $0) }) {
                    GeneratorRender(item: item)
                }
            }
            .buttonStyle(.card)
            .accessibilityIdentifier("create.generator.\(item.id)")
        }
    }

    /// Until AI can pick a generator, Describe It fills Make a Part's sizes.
    private var describeLine: Text {
        guard aiIsOn else {
            return Text("Turn on AI in Settings › AI", tableName: "Create", comment: "Create's home: why Describe It is off")
        }
        return source.items.isEmpty || openGenerator == nil
            ? Text("Say what you need; AI suggests the sizes", tableName: "Create", comment: "Create's home: what Describe It does before generators")
            : Text("Say what you need; AI picks and fills a generator", tableName: "Create", comment: "Create's home: what Describe It does")
    }

    /// A tile on the shelf: art on top, the name, and a line of what it makes.
    struct Tile<Art: View>: View {
        let title: Text
        let line: Text?
        var marksAI = false
        @ViewBuilder let art: Art

        var body: some View {
            VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                Color.clear
                    .aspectRatio(4 / 3, contentMode: .fit)
                    .overlay { art }
                    .clipShape(.rect(cornerRadius: Tokens.Radius.l))
                    .overlay(alignment: .topTrailing) {
                        if marksAI { AIMark().padding(Tokens.Spacing.s) }
                    }
                    .layoutPriority(1)
                    .accessibilityHidden(!marksAI)
                title.font(.headline).lineLimit(2)
                line?.font(.subheadline).foregroundStyle(.secondary).lineLimit(3, reservesSpace: true)
            }
            .multilineTextAlignment(.leading)
            .foregroundStyle(.primary)
            .padding(Tokens.Spacing.m)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .accessibilityElement(children: .combine)
        }
    }

    /// The manifest's render, else its art.
    private struct GeneratorRender: View {
        let item: GeneratorShelfItem

        var body: some View {
            AsyncImage(url: item.thumbnail) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                GeneratedArt(item.art)
            }
        }
    }
}
