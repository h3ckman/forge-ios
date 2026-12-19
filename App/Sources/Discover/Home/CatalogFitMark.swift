// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import ForgeUI
import SwiftUI

/// Whether a model fits the selected printer, as a card's first mark: the kit's marks for fits
/// and too big, and ours for fits turned, which the kit's `PrinterFit` doesn't have.
enum CatalogFitMark {
    static func mark(_ fit: Dimensions.Fit?, printer: String) -> CardMark? {
        switch fit {
        case .fits?:
            ModelCard<EmptyView>.mark(.fits, printer: Text(verbatim: printer))
        case .fitsTurned?:
            CardMark(id: "fit", title: Text("Fits \(printer) Turned", tableName: "Discover", comment: "Card mark: fits once turned on the bed"),
                     systemImage: "rotate.right", tone: .positive)
        case .tooBig?:
            ModelCard<EmptyView>.mark(.tooBig, printer: Text(verbatim: printer))
        case nil:
            nil
        }
    }
}
