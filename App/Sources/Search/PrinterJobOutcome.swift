// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import PrinterKit

/// How a past job ended, as the History list shows it: in words, with a symbol and a job color,
/// so the color is never the only cue (UI-42).
struct PrinterJobOutcome {
    let words: String
    let symbol: String
    let color: AdaptiveColor

    init(_ state: JobState) {
        switch state {
        case .complete:
            words = String(localized: "Finished")
            symbol = "checkmark.circle.fill"
            color = Tokens.Color.Job.done
        case .cancelled:
            words = String(localized: "Cancelled")
            symbol = "xmark.circle"
            color = Tokens.Color.Printer.idle
        case .error:
            words = String(localized: "Failed")
            symbol = "exclamationmark.octagon.fill"
            color = Tokens.Color.Job.failed
        case .printing:
            words = String(localized: "Printing")
            symbol = "printer.fill"
            color = Tokens.Color.Job.inProgress
        case .paused:
            words = String(localized: "Paused")
            symbol = "pause.circle.fill"
            color = Tokens.Color.Job.paused
        case .idle, .other:
            words = String(localized: "Ended")
            symbol = "stop.circle"
            color = Tokens.Color.Printer.idle
        }
    }
}
