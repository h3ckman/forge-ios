// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import PrinterDoctor

/// How a job's end looks in a list: a symbol and a job color for how it ended, beside the
/// cause in words (`DoctorText.cause`), so the color is never the only cue (UI-42).
extension JobEnd {
    var endSymbol: String {
        switch cause {
        case .completed: "checkmark.circle.fill"
        case .inProgress: "printer.fill"
        case .userCancel: "xmark.circle"
        case .unknown where state == .cancelled: "xmark.circle"
        case .klipperError, .shutdown, .interrupted, .unknown: "exclamationmark.octagon.fill"
        }
    }

    var endColor: AdaptiveColor {
        switch cause {
        case .completed: Tokens.Color.Job.done
        case .inProgress: Tokens.Color.Job.inProgress
        case .userCancel: Tokens.Color.Printer.idle
        case .unknown where state == .cancelled: Tokens.Color.Printer.idle
        case .klipperError, .shutdown, .interrupted, .unknown: Tokens.Color.Job.failed
        }
    }
}
