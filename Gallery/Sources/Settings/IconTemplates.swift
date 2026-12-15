// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI
import UIKit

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
        IconTemplate(id: "sunset", name: "Sunset",
                     design: IconDesign(top: .orange, bottom: .pink, tile: .white, accent: Color(red: 0.30, green: 0.12, blue: 0.45), accentIndex: 0)),
        IconTemplate(id: "forest", name: "Forest",
                     design: IconDesign(top: Color(red: 0.18, green: 0.45, blue: 0.30), bottom: Color(red: 0.06, green: 0.20, blue: 0.13),
                                        tile: Color(red: 0.90, green: 0.96, blue: 0.88), accent: .mint)),
        IconTemplate(id: "graphite", name: "Graphite",
                     design: IconDesign(top: Color(white: 0.42), bottom: Color(white: 0.2), tile: Color(white: 0.92), accent: .red, roundness: 0.5)),
        IconTemplate(id: "paper", name: "Paper",
                     design: IconDesign(top: .white, bottom: Color(white: 0.88), tile: Color(white: 0.2), accent: .orange, accentIndex: 1)),
        IconTemplate(id: "neon", name: "Neon",
                     design: IconDesign(top: Color(white: 0.08), bottom: .black, tile: Color(white: 0.22), accent: .mint, gap: 0.09)),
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
                    Text(selected.name).font(.headline)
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
                                Text(template.name).font(.caption)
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
                Button("Use as App Icon", systemImage: "app.badge.checkmark") {}
                    .disabled(true)
            } footer: {
                Text("Coming in Phase 0b: forge's icon tool builds each template into the app as an alternate icon, and Use as App Icon switches to it.")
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
                ColorPicker("Background Top", selection: $design.top, supportsOpacity: false)
                ColorPicker("Background Bottom", selection: $design.bottom, supportsOpacity: false)
                ColorPicker("Tiles", selection: $design.tile, supportsOpacity: false)
                ColorPicker("Accent Tile", selection: $design.accent, supportsOpacity: false)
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
                    Slider(value: $design.gap, in: 0.02...0.12) { Text("Gap") }
                } label: {
                    Text("Gap")
                }
            } header: {
                Text("Shape")
            } footer: {
                Text("Roundness runs from square tiles to circles; Gap sets the space between them.")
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
                Button("Use as App Icon", systemImage: "app.badge.checkmark") {}
                    .disabled(true)
                Button("Reset to Default", systemImage: "arrow.counterclockwise", role: .destructive) { design = .standard }
                    .disabled(design == .standard)
            } footer: {
                Text("Render PNG draws the design at 1024 points square, to share or keep. iOS shows only icons built into the app, so Use as App Icon comes in Phase 0b, when forge's icon tool builds your design in.")
            }
        }
        .navigationTitle("Make Your Own")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: design) { exported = nil }
    }

    private func render() -> URL? {
        let renderer = ImageRenderer(content: TilesIcon(design: design).frame(width: 1024, height: 1024))
        renderer.scale = 1
        guard let data = renderer.uiImage?.pngData() else { return nil }
        let url = FileManager.default.temporaryDirectory.appending(path: "Gallery Icon.png")
        return (try? data.write(to: url)) != nil ? url : nil
    }
}
