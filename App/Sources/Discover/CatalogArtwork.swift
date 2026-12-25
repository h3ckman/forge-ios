// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import ForgeUI
import ModelViewer
import SwiftUI

/// Where Discover and Search go: a model's page, a full list, a shelf's items, a category.
enum CatalogRoute: Hashable {
    case item(CatalogItem)
    case list(title: String, source: CatalogSourceID, query: CatalogQuery)
    /// A shelf drawn from several sources (Discover's Featured): its items, already fetched.
    case shelf(title: String, items: [CatalogItem])
    case category(CatalogCategory)
}

/// A model's picture: the source's image, for an Original built on the device its build drawn
/// on the device, or for a recent project the picture Library draws of its model.
struct CatalogArtwork: View {
    let item: CatalogItem
    let model: DiscoverModel
    /// A built Original's sizes, millimeters by setting id; nil for its preset.
    var sizes: [String: Double]? = nil
    /// Width over height; the picture fills it and is cropped to it.
    var aspect: CGFloat = 4 / 3
    /// Whether the category's symbol stands in while there's no picture; off where words lie
    /// over the art (Discover's hero card), which leaves the plain fill.
    var drawsSymbol = true
    @State private var rendered: UIImage?
    @Environment(\.colorScheme) private var colorScheme
    @Environment(ProjectsStore.self) private var projects: ProjectsStore?

    var body: some View {
        Color.clear
            .aspectRatio(aspect, contentMode: .fit)
            .overlay { content }
            .clipped()
            .accessibilityHidden(true)
    }

    private var content: some View {
        ZStack {
            Rectangle().fill(.fill.tertiary)
            if let original = BuiltOriginal(item) {
                if let rendered {
                    Image(uiImage: rendered).resizable().scaledToFit().padding(Tokens.Spacing.m)
                } else {
                    placeholder
                }
                Color.clear.task(id: "\(sizes ?? [:])") { await render(original) }
            } else if let cover = model.cover(of: item), let projects {
                LibraryThumbnail(file: cover, location: projects.location(of: cover.url), side: 240)
                    .id(cover.url)
            } else if model.loadsImages, let url = item.images.first.map({ $0.thumbnail ?? $0.url }) {
                AsyncImage(url: url, transaction: Transaction(animation: .default)) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        placeholder
                    }
                }
            } else {
                placeholder
            }
        }
    }

    @ViewBuilder private var placeholder: some View {
        if drawsSymbol {
            Image(systemName: Self.symbol(for: item))
                .font(.largeTitle)
                .foregroundStyle(.secondary)
        }
    }

    static func symbol(for item: CatalogItem) -> String {
        switch item.source {
        case .recent: "folder"
        case .originals: "cube"
        default: item.categories.first.map(CategoryStyle.symbol) ?? "cube.transparent"
        }
    }

    private func render(_ original: BuiltOriginal) async {
        // Sizes the core can't build keep the last picture; the page says what's wrong with them.
        guard let mesh = try? await original.build(sizes ?? [:]).triangleMesh, !mesh.isEmpty else { return }
        let tint: SIMD3<Double> = colorScheme == .dark ? [0.72, 0.76, 0.82] : [0.55, 0.60, 0.68]
        let image = await Task.detached(priority: .userInitiated) {
            ModelSnapshot.render(mesh, pixels: 360, color: tint).map { UIImage(cgImage: $0) }
        }.value
        rendered = image
    }
}

/// Icons for the shared categories (forge `catalog/categories.json`).
enum CategoryStyle {
    static func symbol(_ id: String) -> String {
        switch id {
        case "calibration": "ruler"
        case "parts": "gearshape.2"
        case "household": "house"
        case "tools": "wrench.and.screwdriver"
        case "gadgets": "iphone.gen3"
        case "toys-and-games": "gamecontroller"
        case "learning": "graduationcap"
        case "art": "paintpalette"
        case "hobby": "puzzlepiece"
        case "fashion": "tshirt"
        default: "square.grid.2x2"
        }
    }
}

extension Dimensions {
    /// "127 × 127 × 74 mm"
    var formatted: String {
        let style = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(0...1))
        return String(localized: "\(x.formatted(style)) × \(y.formatted(style)) × \(z.formatted(style)) mm")
    }
}
