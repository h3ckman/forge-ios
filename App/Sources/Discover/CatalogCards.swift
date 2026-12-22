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

extension View {
    /// The catalogue's pages, for any navigation stack that links into them.
    func catalogDestinations(_ model: DiscoverModel) -> some View {
        navigationDestination(for: CatalogRoute.self) { route in
            switch route {
            case .item(let item): CatalogItemDestinationView(item: item, model: model, projects: .shared, sites: .shared)
            case .list(let title, let source, let query): CatalogListView(title: title, source: source, query: query, model: model)
            case .shelf(let title, let items): CatalogShelfView(title: title, items: items, model: model)
            case .category(let category): CatalogCategoryView(category: category, model: model)
            }
        }
    }
}

/// A model's picture: the source's image, or for an Original built on the device, its build
/// drawn on the device.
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

/// The licence in a word or two, on every card (D-23, D-33).
struct LicenseLabel: View {
    let license: CatalogLicense
    var body: some View {
        Label(license.isPublicDomain ? String(localized: "Public domain") : license.name,
              systemImage: license.isPublicDomain ? "checkmark.seal" : "c.circle")
            .labelStyle(.titleAndIcon)
    }
}

/// Whether the model fits the selected printer; nothing when there's no printer or size.
struct FitLabel: View {
    let fit: Dimensions.Fit?
    var body: some View {
        switch fit {
        case .fits?: Label("Fits your printer", systemImage: "checkmark.circle")
        case .fitsTurned?: Label("Fits turned", systemImage: "rotate.right")
        case .tooBig?: Label("Too big for your printer", systemImage: "exclamationmark.triangle").foregroundStyle(Tokens.Color.Status.warning)
        case nil: EmptyView()
        }
    }
}

/// A model in a row or a grid: picture, title, who made it, licence, and fit.
struct CatalogCard: View {
    let item: CatalogItem
    let model: DiscoverModel
    var width: CGFloat? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            CatalogArtwork(item: item, model: model)
                .clipShape(.rect(cornerRadius: Tokens.Radius.m))
            VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                Text(item.title)
                    .font(.headline)
                    .foregroundStyle(.primary)
                    .lineLimit(2, reservesSpace: true)
                if item.source == .recent {
                    Text(item.summary ?? "")
                } else {
                    if let creator = item.creator?.name { Text(creator).lineLimit(1) }
                    LicenseLabel(license: item.license).lineLimit(1)
                    FitLabel(fit: model.fit(item.printSize))
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.leading)
        }
        .frame(width: width, alignment: .topLeading)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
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
