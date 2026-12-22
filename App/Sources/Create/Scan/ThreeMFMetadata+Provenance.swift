// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Sampo3DFormats
import Sampo3DGeometry

extension [ThreeMFMetadata] {
    /// Where a model came from, as a 3MF's core metadata: its title, the app, the day it was
    /// made (UTC) and one line on its source, as Thingforge's scans and kept plates have always
    /// carried them.
    static func provenance(_ provenance: MeshRecipe.Provenance) -> [ThreeMFMetadata] {
        [ThreeMFMetadata(name: "Title", value: provenance.title),
         ThreeMFMetadata(name: "Application", value: provenance.application),
         ThreeMFMetadata(name: "CreationDate", value: provenance.created.formatted(Date.ISO8601FormatStyle(timeZone: .gmt).year().month().day())),
         ThreeMFMetadata(name: "Description", value: provenance.source)]
    }
}
