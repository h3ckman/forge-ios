// SPDX-License-Identifier: AGPL-3.0-only
import CatalogKit
import Foundation

/// Whether a model fits the selected printer, in words and a symbol, never color alone (UI-42).
/// The kit's `PrinterFit` has no "turned", so the page says it here.
struct ModelFit: Equatable {
    enum Verdict: Equatable { case fits, fitsTurned, tooBig }
    enum Tone: Equatable { case positive, caution }

    /// Nil when there's no printer with a build volume, or the source gives no size.
    let verdict: Verdict?
    /// The verdict in a sentence, or why there's none.
    let line: String

    init(size: Dimensions?, bed: (name: String, volume: Dimensions)?) {
        guard let bed else {
            verdict = nil
            line = String(localized: "Add a printer with its build volume to see whether models fit.", table: "Discover",
                          comment: "Model page: under the facts, with no printer")
            return
        }
        guard let size else {
            verdict = nil
            line = String(localized: "The source doesn't give a size; the plate shows it once the model is on it.",
                          table: "Discover", comment: "Model page: under the facts, when the size isn't known")
            return
        }
        let volume = bed.volume.formatted
        switch size.fit(in: bed.volume) {
        case .fits:
            verdict = .fits
            line = String(localized: "Fits \(bed.name) (\(volume))", table: "Discover",
                          comment: "Model page: the fit in words; the printer's name and build volume")
        case .fitsTurned:
            verdict = .fitsTurned
            line = String(localized: "Fits \(bed.name) turned 90° on the bed", table: "Discover",
                          comment: "Model page: the fit in words; the printer's name")
        case .tooBig:
            verdict = .tooBig
            line = String(localized: "Bigger than \(bed.name) (\(volume)): scale it down on the plate", table: "Discover",
                          comment: "Model page: the fit in words; the printer's name and build volume")
        }
    }

    /// The fact's value in the strip.
    var value: String? {
        switch verdict {
        case .fits: String(localized: "Fits", table: "Discover", comment: "Model page: the Fit fact's value")
        case .fitsTurned: String(localized: "Fits Turned", table: "Discover", comment: "Model page: the Fit fact's value")
        case .tooBig: String(localized: "Too Big", table: "Discover", comment: "Model page: the Fit fact's value")
        case nil: nil
        }
    }

    var systemImage: String? {
        switch verdict {
        case .fits: "checkmark.circle"
        case .fitsTurned: "rotate.right"
        case .tooBig: "exclamationmark.triangle"
        case nil: nil
        }
    }

    var tone: Tone? {
        switch verdict {
        case .fits, .fitsTurned: .positive
        case .tooBig: .caution
        case nil: nil
        }
    }
}
