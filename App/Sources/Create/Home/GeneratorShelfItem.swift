// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import Foundation

/// A built generator as Create's shelf shows it: what its manifest gives, and nothing else.
struct GeneratorShelfItem: Identifiable, Hashable, Sendable {
    let id: String
    /// The manifest's title, named for what it makes.
    let name: String
    let summary: String?
    /// The manifest's render of what it makes.
    let thumbnail: URL?
    /// The art drawn while there's no render.
    let art: ArtRecipe
}
