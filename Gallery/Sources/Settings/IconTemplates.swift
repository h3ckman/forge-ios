// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import UIKit

/// The parts of the Gallery's icon that a template or Make Your Own changes: the ground and the
/// kit's blocks, a 2×2 grid of rounded tiles.
struct IconDesign: Equatable {
    var top: Color
    var bottom: Color
    /// The four blocks' colors, reading order: top left, top right, bottom left, bottom right.
    var tiles: [Color]
    /// The blocks' corner radius as a share of their side.
    var roundness = 0.24
    /// The gap between blocks as a share of the icon's side.
    var gap = 0.055

    /// Three blocks in one color at rising strength and one accent, as the Gallery's first icon
    /// drew them in white and orange.
    init(top: Color, bottom: Color, tile: Color, accent: Color, accentIndex: Int = 3, roundness: Double = 0.24, gap: Double = 0.055) {
        let strengths = [0.55, 0.78, 0.95]
        var others = strengths.makeIterator()
        self.init(top: top, bottom: bottom,
                  tiles: (0..<4).map { $0 == accentIndex ? accent : tile.opacity(others.next() ?? 1) },
                  roundness: roundness, gap: gap)
    }

    init(top: Color, bottom: Color, tiles: [Color], roundness: Double = 0.24, gap: Double = 0.055) {
        self.top = top
        self.bottom = bottom
        self.tiles = tiles
        self.roundness = roundness
        self.gap = gap
    }

    /// The shipping icon, `Gallery.icon`: the gallery row in forge `tools/icons/variants.py`, on the
    /// graphite ground of Thingforge's icon (`BACKGROUND` in forge `tools/icons/build.py`).
    static let standard = IconDesign(
        top: Color(red: 0.165, green: 0.200, blue: 0.259), bottom: Color(red: 0.090, green: 0.118, blue: 0.153),
        tiles: [Color(Tokens.Brand.tertiary.dark), Color(Tokens.Brand.secondary.dark),
                Color(Tokens.Brand.emberLine), Color(Tokens.Color.accent.dark)])
}

/// The Gallery's icon drawn from an `IconDesign`: the ground and the four blocks, centered, at the
/// size `variants.py` draws them (300 of 1024).
struct GalleryIconArt: View {
    let design: IconDesign

    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            let tile = side * 300 / 1024
            let gap = side * design.gap
            let origin = (side - 2 * tile - gap) / 2
            ZStack(alignment: .topLeading) {
                LinearGradient(colors: [design.top, design.bottom], startPoint: .top, endPoint: .bottom)
                ForEach(design.tiles.indices, id: \.self) { index in
                    RoundedRectangle(cornerRadius: tile * design.roundness, style: .continuous)
                        .fill(design.tiles[index])
                        .frame(width: tile, height: tile)
                        .offset(x: origin + CGFloat(index % 2) * (tile + gap), y: origin + CGFloat(index / 2) * (tile + gap))
                }
            }
            .frame(width: side, height: side)
        }
        .aspectRatio(1, contentMode: .fit)
        .environment(\.layoutDirection, .leftToRight)
    }
}

/// A design as the home screen shows it: the squircle mask and a hairline edge.
struct IconFrame: View {
    let design: IconDesign
    let side: Double

    var body: some View {
        GalleryIconArt(design: design)
            .frame(width: side, height: side)
            .clipShape(.rect(cornerRadius: side * 0.225, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: side * 0.225, style: .continuous).strokeBorder(.separator, lineWidth: 0.5)
            }
    }
}

/// Ready-made versions of the Gallery's icon.
private struct IconTemplate: Identifiable {
    let id: String
    let name: LocalizedStringResource
    let design: IconDesign

    static let all: [IconTemplate] = [
        IconTemplate(id: "workshop", name: "Workshop", design: .standard),
        IconTemplate(id: "blueprint", name: "Blueprint",
                     design: IconDesign(top: Color(red: 0.16, green: 0.36, blue: 0.75), bottom: Color(red: 0.06, green: 0.17, blue: 0.42),
                                        tile: .white, accent: .yellow, roundness: 0.12)),
        IconTemplate(id: "bronze", name: "Bronze",
                     design: IconDesign(top: Color(Tokens.Brand.secondary.dark), bottom: Color(Tokens.Brand.secondary.lightIncreasedContrast),
                                        tile: Color(Tokens.Brand.emberLine), accent: Color(Tokens.Color.accent.light), accentIndex: 0)),
        IconTemplate(id: "forest", name: "Forest",
                     design: IconDesign(top: Color(red: 0.18, green: 0.45, blue: 0.30), bottom: Color(red: 0.06, green: 0.20, blue: 0.13),
                                        tile: Color(red: 0.90, green: 0.96, blue: 0.88), accent: .mint)),
        IconTemplate(id: "graphite", name: "Graphite",
                     design: IconDesign(top: Color(white: 0.42), bottom: Color(white: 0.2), tile: Color(white: 0.92), accent: .red, roundness: 0.5)),
        IconTemplate(id: "paper", name: "Paper",
                     design: IconDesign(top: .white, bottom: Color(white: 0.86), tile: Color(white: 0.2), accent: .orange, accentIndex: 1)),
        IconTemplate(id: "neon", name: "Neon",
                     design: IconDesign(top: Color(white: 0.08), bottom: .black, tile: Color(white: 0.22), accent: .mint, gap: 0.09)),
        IconTemplate(id: "spool", name: "Spool",
                     design: IconDesign(top: .teal, bottom: .indigo, tile: .white, accent: .orange, accentIndex: 2, roundness: 0.5)),
    ]
}

/// Settings › App Icon › Templates: pick one in iOS's own inline `Picker` to preview it
/// large, or take it into Make Your Own.
struct IconTemplatesPage: View {
    @State private var selection = IconTemplate.all[0].id
    @ScaledMetric(relativeTo: .body) private var cardSide = 44.0
    @ScaledMetric(relativeTo: .largeTitle) private var previewSide = 128.0

    private var selected: IconTemplate { IconTemplate.all.first { $0.id == selection } ?? IconTemplate.all[0] }

    private enum Route: Hashable { case customize }

    var body: some View {
        Form {
            Section {
                VStack(spacing: Tokens.Spacing.s) {
                    IconFrame(design: selected.design, side: previewSide)
                        .animation(.default, value: selection)
                    Text(selected.name).textRole(.header).font(.headline)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, Tokens.Spacing.s)
                .accessibilityElement(children: .combine)
            }

            Section {
                Picker(selection: $selection) {
                    ForEach(IconTemplate.all) { template in
                        Label {
                            Text(template.name)
                        } icon: {
                            IconFrame(design: template.design, side: cardSide).accessibilityHidden(true)
                        }
                        .labelStyle(.titleAndIcon)
                        .tag(template.id)
                        .accessibilityIdentifier("settings.appIcon.template.\(template.id)")
                    }
                } label: {
                    Text("Templates")
                }
                .pickerStyle(.inline)
                .labelsHidden()
            } header: {
                Text("Templates")
            }

            Section {
                NavigationLink(value: Route.customize) {
                    Label("Customize This Template", systemImage: "slider.horizontal.3")
                }
            } footer: {
                Text("iOS shows only icons built into the app. To make a template one, add it as a row in forge's tools/icons/variants.py and install the icons again.")
            }
        }
        .navigationDestination(for: Route.self) { _ in IconMakerPage(design: selected.design) }
        .navigationTitle("Templates")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Settings › App Icon › Make Your Own: the icon's parts as controls, a live preview, and the
/// result as a PNG to share.
struct IconMakerPage: View {
    @State private var design: IconDesign
    @State private var exported: URL?
    @ScaledMetric(relativeTo: .largeTitle) private var previewSide = 128.0
    @ScaledMetric(relativeTo: .body) private var homeSide = 60.0

    init(design: IconDesign = .standard) {
        _design = State(initialValue: design)
    }

    private static let positions: [LocalizedStringResource] = ["Top Left", "Top Right", "Bottom Left", "Bottom Right"]

    var body: some View {
        Form {
            Section {
                HStack(alignment: .bottom, spacing: Tokens.Spacing.xl) {
                    IconFrame(design: design, side: previewSide)
                    VStack(spacing: Tokens.Spacing.s) {
                        IconFrame(design: design, side: homeSide).environment(\.colorScheme, .light)
                        IconFrame(design: design, side: homeSide).environment(\.colorScheme, .dark)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, Tokens.Spacing.s)
                .accessibilityElement()
                .accessibilityLabel(Text("Icon preview"))
            } footer: {
                Text("Large, and at home screen size.")
            }

            Section {
                ColorPicker("Ground Top", selection: $design.top, supportsOpacity: false)
                ColorPicker("Ground Bottom", selection: $design.bottom, supportsOpacity: false)
            } header: {
                Text("Ground")
            }

            Section {
                ForEach(Self.positions.indices, id: \.self) { index in
                    ColorPicker(selection: $design.tiles[index]) { Text(Self.positions[index]) }
                }
            } header: {
                Text("Blocks")
            }

            Section {
                LabeledContent {
                    Slider(value: $design.roundness, in: 0...0.5) { Text("Roundness") }
                } label: {
                    Text("Roundness")
                }
                LabeledContent {
                    Slider(value: $design.gap, in: 0.02...0.1) { Text("Gap") }
                } label: {
                    Text("Gap")
                }
            } header: {
                Text("Shape")
            } footer: {
                Text("Roundness runs from square blocks to circles; Gap sets the space between them.")
            }

            Section {
                Button("Render PNG", systemImage: "photo") { exported = render() }
                    .accessibilityIdentifier("settings.appIcon.maker.render")
                if let exported {
                    ShareLink(item: exported) {
                        Label("Share Icon PNG", systemImage: "square.and.arrow.up")
                    }
                    .accessibilityIdentifier("settings.appIcon.maker.share")
                }
                Button("Reset to Default", systemImage: "arrow.counterclockwise", role: .destructive) { design = .standard }
                    .disabled(design == .standard)
            } footer: {
                Text("Render PNG draws the design at 1024 points square, to share or keep. iOS shows only icons built into the app, so a design becomes a home screen icon as a row in forge's icon tool.")
            }
        }
        .navigationTitle("Make Your Own")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: design) { exported = nil }
    }

    private func render() -> URL? {
        let renderer = ImageRenderer(content: GalleryIconArt(design: design).frame(width: 1024, height: 1024))
        renderer.scale = 1
        guard let data = renderer.uiImage?.pngData() else { return nil }
        let url = FileManager.default.temporaryDirectory.appending(path: "Gallery Icon.png")
        return (try? data.write(to: url)) != nil ? url : nil
    }
}
