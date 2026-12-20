// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import Sampo3DGeometry
import SwiftUI

/// Where Create's shelf finds the built generators: in the app, the ones Sampo3D's core ships
/// (`BuiltGenerators.core`), so each new generator appears with no UI work.
protocol GeneratorShelfSource {
    /// In the order the shelf shows them.
    var items: [GeneratorShelfItem] { get }
}

/// A fixed list of generators: the core's, or none.
struct BuiltGenerators: GeneratorShelfSource {
    let items: [GeneratorShelfItem]

    /// No generators, so the shelf shows Describe It and Make a Part.
    static let none = BuiltGenerators(items: [])

    /// Every generator Sampo3D's geometry core ships, in the core's order (forge D-61).
    static let core = BuiltGenerators(manifests: Generators.all)

    init(items: [GeneratorShelfItem]) {
        self.items = items
    }

    /// One item per manifest, with its title and summary; the core ships no renders yet, so
    /// each tile draws art seeded by the generator's id.
    init(manifests: [GeneratorManifest]) {
        items = manifests.map { manifest in
            GeneratorShelfItem(id: manifest.id, name: manifest.title, summary: manifest.summary, thumbnail: nil,
                               art: .from(.patterns, seed: Self.seed(manifest.id), color: Self.color(manifest.id)))
        }
    }

    /// A seed that stays the same across launches (`hashValue` doesn't).
    static func seed(_ id: String) -> UInt64 {
        id.unicodeScalars.reduce(5381) { ($0 &* 33) &+ UInt64($1.value) }
    }

    private static func color(_ id: String) -> IdentityColor {
        let colors = IdentityColor.allCases
        return colors[Int(seed(id) % UInt64(colors.count))]
    }
}

extension EnvironmentValues {
    @Entry var generatorShelf: any GeneratorShelfSource = BuiltGenerators.core
}
