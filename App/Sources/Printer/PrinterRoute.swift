// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import PrinterDoctor

/// The pages the Printer tab pushes (SWIFTUI-41, 42). `printerDestinations(store:library:)`
/// says what each one shows.
enum PrinterRoute: Hashable {
    /// The printer doctor's findings.
    case health
    /// The printer's logs, opened at a finding's lines when there is one.
    case log(highlight: LogRange?)
    /// One of the printer's logs, by its file name.
    case logFile(String)
    /// Settings › Printers: the saved printers and adding one.
    case printers
    /// A help page.
    case help(HelpTopic)
}
