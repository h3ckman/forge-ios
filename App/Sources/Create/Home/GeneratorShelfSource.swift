// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// Where Create's shelf finds the built generators. The Generators effort sets one in the
/// environment that reads the core's manifest list, so each generator appears with no UI work.
protocol GeneratorShelfSource {
    /// In the order the shelf shows them.
    var items: [GeneratorShelfItem] { get }
}

/// The stand-in until generators ship: none, so the shelf shows Describe It and Make a Part.
struct BuiltGenerators: GeneratorShelfSource {
    let items: [GeneratorShelfItem]

    static let none = BuiltGenerators(items: [])
}

extension EnvironmentValues {
    @Entry var generatorShelf: any GeneratorShelfSource = BuiltGenerators.none
}
