// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import UIKit

/// The parts of the Gallery's icon that a template or Make Your Own changes: the ground and the
/// 2×2 swatch grid around Thingforge's anvil and spark.
struct IconDesign: Equatable {
    var top: Color
    var bottom: Color
    var tile: Color
    var accent: Color
    /// Which swatch is the accent, 0 to 3, reading order.
    var accentIndex = 3
    /// The swatches' corner radius as a share of their side.
    var roundness = 0.25
    /// The gap between swatches as a share of the icon's side.
    var gap = 0.023

    /// The shipping icon, `Gallery.icon`: the colors of the gallery row in forge `tools/icons/variants.py`.
    static let standard = IconDesign(top: Color(red: 0.514, green: 0.588, blue: 0.678), bottom: Color(red: 0.263, green: 0.325, blue: 0.416),
                                     tile: Color(red: 0.957, green: 0.965, blue: 0.976), accent: Color(Tokens.Color.accent.light))
}

/// The Gallery's icon drawn from an `IconDesign`: the ground, the anvil and spark (`IconMark.png`,
/// from the same tool), and the swatches in the top-left corner, where `variants.py` puts them.
struct GalleryIconArt: View {
    let design: IconDesign

    @MainActor private static let mark = UIImage(named: "IconMark")

    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            let tile = side * 0.1016
            let gap = side * design.gap
            ZStack(alignment: .topLeading) {
                LinearGradient(colors: [design.top, design.bottom], startPoint: .top, endPoint: .bottom)
                if let mark = Self.mark {
                    Image(uiImage: mark).resizable().interpolation(.high).frame(width: side, height: side)
                }
                ForEach(0..<4, id: \.self) { index in
                    RoundedRectangle(cornerRadius: tile * design.roundness, style: .continuous)
                        .fill(index == design.accentIndex ? design.accent : design.tile)
                        .frame(width: tile, height: tile)
                        .shadow(color: .black.opacity(0.4), radius: side * 0.01, y: side * 0.01)
                        .offset(x: side * 0.129 + CGFloat(index % 2) * (tile + gap), y: side * 0.135 + CGFloat(index / 2) * (tile + gap))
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
                     design: IconDesign(top: Color(white: 0.08), bottom: .black, tile: Color(white: 0.22), accent: .mint, gap: 0.04)),
        IconTemplate(id: "spool", name: "Spool",
                     design: IconDesign(top: .teal, bottom: .indigo, tile: .white, accent: .orange, accentIndex: 2, roundness: 0.5)),
    ]
}

/// Settings › App Icon › Templates: pick one to preview it large, or take it into Make Your Own.
struct IconTemplatesPage: View {
    @State private var selection = IconTemplate.all[0].id
    @ScaledMetric(relativeTo: .body) private var cardSide = 64.0
    @ScaledMetric(relativeTo: .largeTitle) private var previewSide = 128.0

    private var selected: IconTemplate { IconTemplate.all.first { $0.id == selection } ?? IconTemplate.all[0] }
    private var columns: [GridItem] { [GridItem(.adaptive(minimum: cardSide + Tokens.Spacing.l), spacing: Tokens.Spacing.m, alignment: .top)] }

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
                LazyVGrid(columns: columns, spacing: Tokens.Spacing.l) {
                    ForEach(IconTemplate.all) { template in
                        Button {
                            selection = template.id
                        } label: {
                            VStack(spacing: Tokens.Spacing.xs) {
                                IconFrame(design: template.design, side: cardSide)
                                Text(template.name).textRole(.caption).font(.caption)
                                Image(systemName: template.id == selection ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(template.id == selection ? AnyShapeStyle(.tint) : AnyShapeStyle(HierarchicalShapeStyle.tertiary))
                            }
                            .frame(maxWidth: .infinity)
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text(template.name))
                        .accessibilityAddTraits(template.id == selection ? .isSelected : [])
                        .accessibilityIdentifier("settings.appIcon.template.\(template.id)")
                    }
                }
                .padding(.vertical, Tokens.Spacing.s)
            } header: {
                Text("Templates")
            }

            Section {
                NavigationLink {
                    IconMakerPage(design: selected.design)
                } label: {
                    Label("Customize This Template", systemImage: "slider.horizontal.3")
                }
            } footer: {
                Text("iOS shows only icons built into the app. To make a template one, add it as a row in forge's tools/icons/variants.py and install the icons again.")
            }
        }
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

    private static let positions: [(LocalizedStringResource, Int)] = [("Top Left", 0), ("Top Right", 1), ("Bottom Left", 2), ("Bottom Right", 3)]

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
                ColorPicker("Swatches", selection: $design.tile, supportsOpacity: false)
                ColorPicker("Accent Swatch", selection: $design.accent, supportsOpacity: false)
                Picker("Accent Position", selection: $design.accentIndex) {
                    ForEach(Self.positions, id: \.1) { name, index in Text(name).tag(index) }
                }
            } header: {
                Text("Colors")
            }

            Section {
                LabeledContent {
                    Slider(value: $design.roundness, in: 0...0.5) { Text("Roundness") }
                } label: {
                    Text("Roundness")
                }
                LabeledContent {
                    Slider(value: $design.gap, in: 0.01...0.05) { Text("Gap") }
                } label: {
                    Text("Gap")
                }
            } header: {
                Text("Swatches")
            } footer: {
                Text("Roundness runs from square swatches to circles; Gap sets the space between them.")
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
