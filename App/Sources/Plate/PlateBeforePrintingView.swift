// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// Before Printing for the plate's slice, a page of the inspector over the Print page.
struct PlateBeforePrintingView: View {
    let handOff: PlateHandOff
    let route: PreflightRoute
    /// The slice's file the page was opened for.
    let gcode: URL

    var body: some View {
        PreflightView(store: handOff.store, record: handOff.model.printer, filename: route.filename, data: route.data,
                      requirements: route.requirements, madeFor: handOff.madeFor, blocker: handOff.startBlocker(for: gcode),
                      kept: .init(start: handOff.start) { clearance in Task { await handOff.start(route, gcode: gcode, clearance: clearance) } })
    }
}
