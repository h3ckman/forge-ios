// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import ForgeUI
import Foundation
import ProjectFormat
import Testing
@testable import Forge

/// The model page's pictures (Phase 2, decision 7): the first rung with something is the only
/// one shown, photos before the catalog's renders, before a render made on the device, before art.
@Suite("Model media")
struct ModelMediaTests {
    private static func url(_ name: String) -> URL { URL(string: "https://example.com/\(name)")! }

    private static func item(images: [String] = [], renders: [String?] = [], categories: [String] = []) -> CatalogItem {
        CatalogItem(id: .init(source: "myminifactory", key: "vase"), title: "Vase", license: .unknown,
                    images: images.map { CatalogImage(url: url($0), thumbnail: url("thumb-\($0)")) },
                    files: renders.enumerated().map { index, render in
                        CatalogFile(name: "part-\(index).stl", url: url("part-\(index).stl"), thumbnail: render.map(url))
                    },
                    categories: categories)
    }

    private static func subject(_ item: CatalogItem) -> ModelPageSubject {
        ModelPageSubject(item: item, source: nil, values: [:])
    }

    @Test func photosComeFirst() {
        let pages = ModelMedia.items(for: Self.subject(Self.item(images: ["a.jpg", "b.jpg"], renders: ["r.png"])), deviceRender: true)
        #expect(pages == [.photo(Self.url("a.jpg"), thumbnail: Self.url("thumb-a.jpg")), .photo(Self.url("b.jpg"), thumbnail: Self.url("thumb-b.jpg"))])
    }

    @Test func rendersInFileOrderWithoutDuplicates() {
        let pages = ModelMedia.items(for: Self.subject(Self.item(renders: ["r1.png", nil, "r2.png", "r1.png"])), deviceRender: true)
        #expect(pages == [.render(Self.url("r1.png")), .render(Self.url("r2.png"))])
    }

    @Test func aRenderOnTheDeviceWhenTheCatalogHasNoPicture() {
        let pages = ModelMedia.items(for: Self.subject(Self.item(renders: [nil])), deviceRender: true)
        #expect(pages == [.device])
    }

    @Test func artWhenThereIsNothingElse() throws {
        let subject = Self.subject(Self.item(categories: ["household"]))
        let pages = ModelMedia.items(for: subject, deviceRender: false)
        let page = try #require(pages.first)
        #expect(pages.count == 1 && page.rung == .art)
        guard case .art(let recipe) = page else { Issue.record("not art"); return }
        #expect(recipe.color == .teal)
        #expect(recipe.category == .modeling)
    }

    @Test func failedPhotosDropToTheNextRung() {
        let item = Self.item(images: ["a.jpg", "b.jpg"], renders: ["r.png"])
        let one = ModelMedia.items(for: Self.subject(item), deviceRender: false, failed: [Self.url("a.jpg")])
        #expect(one == [.photo(Self.url("b.jpg"), thumbnail: Self.url("thumb-b.jpg"))])
        let all = ModelMedia.items(for: Self.subject(item), deviceRender: false, failed: [Self.url("a.jpg"), Self.url("b.jpg")])
        #expect(all == [.render(Self.url("r.png"))])
    }

    @Test func noImagesInTestsAndPreviewsSkipsTheNetworksRungs() {
        let item = Self.item(images: ["a.jpg"], renders: ["r.png"])
        #expect(ModelMedia.items(for: Self.subject(item), deviceRender: true, loadsImages: false) == [.device])
        #expect(ModelMedia.items(for: Self.subject(item), deviceRender: false, loadsImages: false).first?.rung == .art)
    }

    @Test func aLibraryFileHasNoNetworkRungs() {
        let file = ProjectFile(url: URL(fileURLWithPath: "/tmp/Benchy.stl"), kind: .model, folder: "", size: nil, modified: nil)
        let subject = ModelPageSubject(file: file, location: nil)
        #expect(ModelMedia.items(for: subject, deviceRender: true) == [.device])
    }

    /// FNV-1a 64 of the key: the published test vectors, so the seed never changes between runs
    /// or releases.
    @Test func theArtSeedIsStable() {
        #expect(ModelMedia.seed("") == 0xcbf2_9ce4_8422_2325)
        #expect(ModelMedia.seed("a") == 0xaf63_dc4c_8601_ec8c)
        #expect(ModelMedia.seed("foobar") == 0x8594_4171_f739_67e8)
        let subject = Self.subject(Self.item())
        #expect(ModelMedia.art(for: subject) == ModelMedia.art(for: Self.subject(Self.item())))
        #expect(ModelMedia.art(for: subject).seed == ModelMedia.seed("myminifactory:vase"))
    }

    @Test func unknownCategoriesAreGraphite() {
        #expect(ModelMedia.color(category: nil) == .graphite)
        #expect(ModelMedia.color(category: "spaceships") == .graphite)
    }
}
