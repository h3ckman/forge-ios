// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import ForgeUI
import TipKit
import PrinterDoctor
import PrinterKit

enum DoctorStyle {
    static func color(_ severity: Severity?) -> AdaptiveColor {
        switch severity {
        case .ok: Tokens.Color.Status.success
        case .watch: Tokens.Color.Status.warning
        case .problem: Tokens.Color.Status.critical
        case nil: Tokens.Color.Printer.offline
        }
    }

    static func symbol(_ severity: Severity?) -> String {
        switch severity {
        case .ok: "checkmark.seal.fill"
        case .watch: "exclamationmark.triangle.fill"
        case .problem: "exclamationmark.octagon.fill"
        case nil: "stethoscope"
        }
    }
}

/// The printer doctor's first finding worth a look.
struct PrinterHealthTip: Tip {
    /// Set the first time the doctor finds something worth a look.
    @Parameter static var needsLook: Bool = false

    var id: String { "printer.health" }
    var title: Text { Text("Thingforge spotted something") }
    var message: Text? { Text("It read the printer's logs and found something worth a look. Open the card to see what, and the log lines behind it.") }
    var image: Image? { Image(systemName: "stethoscope") }
    var actions: [Action] { [Action(id: "learnMore", title: String(localized: "Learn more"))] }
    var rules: [Rule] {
        [#Rule(TipsSetting.$showsTips) { $0 }, #Rule(Self.$needsLook) { $0 }]
    }
}
