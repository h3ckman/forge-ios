// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import ForgeUI
import Foundation

/// The pictures at the top of a model's page, in the order Alex chose (Phase 2, decision 7): the
/// source's photos, else the catalog's renders of its files, else a render of the model made on
/// this device, else art. Only the first rung that has something is shown.
enum ModelMedia {
    enum Rung: Int, Comparable, CaseIterable {
        case photos, renders, device, art

        static func < (a: Rung, b: Rung) -> Bool { a.rawValue < b.rawValue }
    }

    enum Page: Hashable, Identifiable {
        /// One of the source's own pictures; its thumbnail shows while it loads.
        case photo(URL, thumbnail: URL?)
        /// The catalog's render of one of its files.
        case render(URL)
        /// A still render of the model, drawn on this device.
        case device
        case art(ArtRecipe)

        var id: String {
            switch self {
            case .photo(let url, _): "photo:\(url.absoluteString)"
            case .render(let url): "render:\(url.absoluteString)"
            case .device: "device"
            case .art(let recipe): "art:\(recipe.seed)"
            }
        }

        var rung: Rung {
            switch self {
            case .photo: .photos
            case .render: .renders
            case .device: .device
            case .art: .art
            }
        }
    }

    /// The pages to show.
    /// - Parameters:
    ///   - deviceRender: Whether a render made on this device is ready or coming: a Library
    ///     file, an Original, or a model this page downloaded.
    ///   - loadsImages: False in tests and previews, which skip the network's rungs.
    ///   - failed: Pictures that didn't load; once all of a rung's have failed, the next takes over.
    static func items(for subject: ModelPageSubject, deviceRender: Bool, loadsImages: Bool = true,
                      failed: Set<URL> = []) -> [Page] {
        if loadsImages, let item = subject.item {
            let photos = item.images.filter { !failed.contains($0.url) }.map { Page.photo($0.url, thumbnail: $0.thumbnail) }
            if !photos.isEmpty { return photos }
            var seen = Set<URL>()
            let renders = item.files.compactMap(\.thumbnail).filter { !failed.contains($0) && seen.insert($0).inserted }
            if !renders.isEmpty { return renders.map(Page.render) }
        }
        if deviceRender { return [.device] }
        return [.art(art(for: subject))]
    }

    /// Art for a model with no picture: always the same for the same model.
    static func art(for subject: ModelPageSubject) -> ArtRecipe {
        ArtRecipe.from(.modeling, seed: seed(subject.key), color: color(category: subject.categories.first))
    }

    /// FNV-1a over the key's UTF-8, fixed for good: `hashValue` changes with every launch.
    static func seed(_ key: String) -> UInt64 {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in key.utf8 {
            hash ^= UInt64(byte)
            hash &*= 0x0000_0100_0000_01b3
        }
        return hash
    }

    /// The category's color, as Discover's category tiles draw it (Phase 2's category table).
    static func color(category: String?) -> IdentityColor {
        switch category {
        case "calibration": .orange
        case "parts": .blue
        case "household": .teal
        case "tools": .red
        case "gadgets": .indigo
        case "toys-and-games": .purple
        case "learning": .green
        case "art": .pink
        case "hobby": .mint
        case "fashion": .brown
        default: .graphite
        }
    }
}
