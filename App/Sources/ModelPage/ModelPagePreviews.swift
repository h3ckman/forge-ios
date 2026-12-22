// SPDX-License-Identifier: AGPL-3.0-only
#if DEBUG
import CatalogKit
import CatalogKitApple
import ForgeUI
import ProjectFormat
import SwiftUI

// The model page at every layout class and an accessibility size, in its main states: an
// Original with its sizes, a site's model with photos, a model with no picture (art), a paid
// model that only links out, and a Library file.

enum ModelPagePreviewSample {
    case original, photos, art, linkOnly, file

    @MainActor func route(in discover: DiscoverModel) -> ModelPageRoute {
        switch self {
        case .original:
            return .catalog(discover.content?.originals.first { $0.access == .build } ?? Self.vase)
        case .photos:
            return .catalog(Self.vase)
        case .art:
            var item = Self.vase
            item.id = .init(source: .featured, key: "preview-bracket")
            item.title = "Shelf Bracket"
            item.images = []
            item.flags = [.remix]
            item.categories = ["household"]
            return .catalog(item)
        case .linkOnly:
            var item = Self.vase
            item.id = .init(source: "myminifactory", key: "preview-dragon")
            item.title = "Articulated Dragon"
            item.flags = [.paid]
            item.images = []
            item.categories = ["toys-and-games"]
            return .catalog(item)
        case .file:
            let url = URL.temporaryDirectory.appendingPathComponent("Benchy.stl")
            return .file(ProjectFile(url: url, kind: .model, folder: "", size: 1_843_200, modified: .now))
        }
    }

    static let vase = CatalogItem(
        id: .init(source: "myminifactory", key: "preview-vase"), title: "Spiral Vase",
        summary: "A vase printed in one wall, spiralling up from a round foot to a wavy rim. It prints without supports in about two hours.",
        instructions: "Print in vase mode with a 0.6 mm nozzle for a sturdier wall. Use three bottom layers.",
        creator: CatalogCreator(name: "Ada Maker", url: URL(string: "https://www.myminifactory.com/users/ada")),
        license: CatalogLicense(id: "CC-BY-4.0", name: "CC BY 4.0", url: URL(string: "https://creativecommons.org/licenses/by/4.0/")),
        images: [CatalogImage(url: URL(string: "https://example.com/vase-1.jpg")!), CatalogImage(url: URL(string: "https://example.com/vase-2.jpg")!)],
        files: [CatalogFile(name: "spiral-vase.stl", url: URL(string: "https://example.com/spiral-vase.stl")!, bytes: 2_400_000,
                            dimensions: Dimensions(x: 120, y: 120, z: 180), downloads: 1_240),
                CatalogFile(name: "spiral-vase-tall.stl", url: URL(string: "https://example.com/spiral-vase-tall.stl")!, bytes: 3_100_000,
                            dimensions: Dimensions(x: 120, y: 120, z: 240))],
        pageURL: URL(string: "https://www.myminifactory.com/object/preview-vase"),
        dimensions: Dimensions(x: 120, y: 120, z: 180), categories: ["art"],
        notes: ["Prints well in PLA at 0.2 mm layers."], material: "PLA", nozzle: 0.4, printMinutes: 130, filamentGrams: 42,
        flags: [.staffPick, .presupported])
}

struct ModelPagePreview: View {
    let sample: ModelPagePreviewSample
    let layout: WorkspaceLayout
    @State private var discover: DiscoverModel = {
        let model = DiscoverModel(savedFile: nil, projects: { [] })
        model.bedOverride = ("Ender 3 Pro", Dimensions(x: 220, y: 220, z: 250))
        return model
    }()
    @State private var sites = DiscoverSites(config: CatalogSiteConfig(), tokens: MemorySiteTokenStore(),
                                             defaults: UserDefaults(suiteName: "model-page-preview") ?? .standard)

    init(_ sample: ModelPagePreviewSample, _ layout: WorkspaceLayout = .compact) {
        self.sample = sample
        self.layout = layout
    }

    var body: some View {
        NavigationStack {
            ModelPageView(route: sample.route(in: discover), discover: discover, projects: .shared, sites: sites)
        }
        .environment(AppRouter())
        .environment(\.workspaceLayout, layout)
        .environment(\.horizontalSizeClass, layout == .compact ? .compact : .regular)
    }
}

#Preview("Original · compact") { ModelPagePreview(.original) }
#Preview("Original · expanded") { ModelPagePreview(.original, .expanded) }
#Preview("Original · compact · AX5") { ModelPagePreview(.original).dynamicTypeSize(.accessibility5) }
#Preview("Photos · compact") { ModelPagePreview(.photos) }
#Preview("Photos · expanded") { ModelPagePreview(.photos, .expanded) }
#Preview("Photos · compact · AX5") { ModelPagePreview(.photos).dynamicTypeSize(.accessibility5) }
#Preview("Art · compact") { ModelPagePreview(.art) }
#Preview("Art · expanded") { ModelPagePreview(.art, .expanded) }
#Preview("Art · compact · AX5") { ModelPagePreview(.art).dynamicTypeSize(.accessibility5) }
#Preview("Link only · compact") { ModelPagePreview(.linkOnly) }
#Preview("Link only · expanded") { ModelPagePreview(.linkOnly, .expanded) }
#Preview("Link only · compact · AX5") { ModelPagePreview(.linkOnly).dynamicTypeSize(.accessibility5) }
#Preview("Library file · compact") { ModelPagePreview(.file) }
#Preview("Library file · expanded") { ModelPagePreview(.file, .expanded) }
#Preview("Library file · compact · AX5") { ModelPagePreview(.file).dynamicTypeSize(.accessibility5) }
#endif
