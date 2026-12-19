// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import Foundation
import SwiftUI

/// The snippet cards the printer intents show with the overhaul switch on: the status card for
/// Printer Status and Time Left, the confirmation for Pause and Resume, and a message when the
/// print isn't in a state to pause or resume. Nil, or the old flow, with the switch off.
@MainActor
enum PrinterSnippets {
    static var isOn: Bool { OverhaulSwitch.rebuilt.isOn }

    /// The printer's status card; nil with the switch off.
    static func status(of store: PrinterStore) -> PrinterSnippetView? {
        guard isOn else { return nil }
        return PrinterSnippetView(content: .status(PrintStatus(store: store, touch: touch(of: store), units: .saved())))
    }

    /// Why Pause or Resume can't run now, and what helps.
    static func blocked(_ reason: JobIntentCheck.Reason) -> PrinterSnippetView {
        switch reason {
        case .cannotControl:
            PrinterSnippetView(content: .message(title: "Can't Pause or Resume Here",
                                                 message: "Use the printer's own screen, or its host's page.",
                                                 systemImage: "hand.raised.fill"))
        case .alreadyPaused:
            PrinterSnippetView(content: .message(title: "Already Paused",
                                                 message: "Ask to resume the print when you're ready.",
                                                 systemImage: "pause.circle.fill"))
        case .alreadyPrinting:
            PrinterSnippetView(content: .message(title: "Already Printing",
                                                 message: "Ask to pause it if you need to.",
                                                 systemImage: "printer.fill"))
        case .nothingPrinting:
            PrinterSnippetView(content: .message(title: "Nothing Printing",
                                                 message: "Start a print from Thingforge, then ask again.",
                                                 systemImage: "printer"))
        }
    }

    /// What's about to happen, under Siri's question and above its buttons. The dialog names the
    /// file and the percent, so the card names the action, its consequence and the printer.
    static func confirmation(_ action: JobIntentCheck.Action, store: PrinterStore) -> ConfirmationSnippet {
        let color = touch(of: store)?.color
        return switch action {
        case .pause:
            ConfirmationSnippet(title: Text("Pause Print"), message: Text("The printer parks the head and waits for you to resume."),
                                systemImage: "pause.circle.fill", printer: Text(store.printerName), color: color)
        case .resume:
            ConfirmationSnippet(title: Text("Resume Print"), message: Text("Check that the bed and the nozzle are clear first."),
                                systemImage: "play.circle.fill", printer: Text(store.printerName), color: color)
        }
    }

    /// The saved printer's look, for its color and symbol.
    private static func touch(of store: PrinterStore) -> PersonalTouch? {
        PrinterLibrary.shared.records.first { $0.id == store.printerID }?.touch
    }
}
