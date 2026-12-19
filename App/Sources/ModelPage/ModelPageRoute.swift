// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import ProjectFormat

/// A model's page, from wherever it's opened: a catalog's model (Discover and Search push it as
/// `CatalogRoute.item`) or a model file in Library.
enum ModelPageRoute: Hashable {
    case catalog(CatalogItem)
    case file(ProjectFile)
}
