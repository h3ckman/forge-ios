// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import PrinterKit

/// A printer camera the Printer tab can show: its name, where its still comes from, and how
/// it's mounted, as the picture must turn to look upright.
struct PrinterCamera: Identifiable, Hashable {
    let name: String
    let snapshotURL: URL
    /// Clockwise quarter turns, applied after `flipped`.
    let quarterTurns: Int
    /// Mirrored left to right, before the turns.
    let flipped: Bool

    var id: String { name }

    /// The camera, when it's on and gives stills. The host turns the picture, then flips it on
    /// the screen's axes (as the preflight's still does); here that's one mirror and some turns,
    /// since a vertical flip is a horizontal one turned half way round, and a mirror before a
    /// turn reverses it.
    init?(_ webcam: Webcam) {
        guard webcam.isEnabled, let url = webcam.snapshotURL else { return nil }
        name = webcam.name
        snapshotURL = url
        let turns = webcam.rotation / 90
        flipped = webcam.flipHorizontal != webcam.flipVertical
        let quarterTurns = (flipped ? -turns : turns) + (webcam.flipVertical ? 2 : 0)
        self.quarterTurns = (quarterTurns % 4 + 4) % 4
    }

    /// The printer's cameras that the tab can show, in the printer's order.
    static func all(in webcams: [Webcam]) -> [PrinterCamera] { webcams.compactMap(PrinterCamera.init) }
}
