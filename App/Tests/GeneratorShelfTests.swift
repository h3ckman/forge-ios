// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import Foundation
import Sampo3DGeometry
import Testing
@testable import Forge

@Suite("Create: the Generators shelf") @MainActor
struct GeneratorShelfTests {
    struct Source: GeneratorShelfSource {
        let items: [GeneratorShelfItem]
    }

    static func item(_ id: String) -> GeneratorShelfItem {
        GeneratorShelfItem(id: id, name: id, summary: nil, thumbnail: nil, art: .from(.patterns, seed: 1, color: .blue))
    }

    @Test("The stand-in has no generators, so the shelf shows Describe It and Make a Part")
    func standInIsEmpty() {
        #expect(BuiltGenerators.none.items.isEmpty)
        #expect(GeneratorShelfView.Entry.all(from: BuiltGenerators.none, canOpen: true) == [.describeIt, .makeAPart])
    }

    @Test("The app's shelf lists the generators Sampo3D ships, by their manifests' titles, in the core's order")
    func coreGenerators() {
        let items = BuiltGenerators.core.items
        #expect(items.map(\.id) == Generators.all.map(\.id))
        #expect(Set(items.map(\.name)).isSuperset(of: ["Name Keychain", "Name Plate"]))
        let keychain = items.first { $0.id == "text-keychain" }
        #expect(keychain?.summary == Generators.manifest("text-keychain")?.summary)
        #expect(keychain?.thumbnail == nil)
    }

    @Test("A generator's art stays the same from one launch to the next")
    func stableArt() {
        #expect(BuiltGenerators.seed("name-plate") == BuiltGenerators.seed("name-plate"))
        #expect(BuiltGenerators.seed("name-plate") != BuiltGenerators.seed("text-keychain"))
        #expect(BuiltGenerators(manifests: Generators.all).items == BuiltGenerators.core.items)
    }

    @Test("A source's generators follow Describe It and Make a Part, in its order")
    func itemsInOrder() {
        let source = Source(items: [Self.item("name-keychain"), Self.item("name-plate"), Self.item("fit-test")])
        let entries = GeneratorShelfView.Entry.all(from: source, canOpen: true)
        #expect(entries.first == .describeIt)
        #expect(entries.map(\.id) == ["describe-it", "make-a-part", "generator.name-keychain", "generator.name-plate", "generator.fit-test"])
    }

    @Test("With nothing to open them, generators don't show")
    func hiddenWithoutAnOpener() {
        let source = Source(items: [Self.item("name-keychain")])
        #expect(GeneratorShelfView.Entry.all(from: source, canOpen: false) == [.describeIt, .makeAPart])
    }
}
