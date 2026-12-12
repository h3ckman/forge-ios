// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import PrinterKit

/// What went wrong talking to a printer, in words that say what to do next. PrinterKit's
/// own descriptions say what happened; these add the step the person can take, and for an
/// upload and print, whether the file is already on the printer (forge D-17: nothing is
/// started behind their back, so they need to know where things stand).
enum PrinterErrorText {
    /// Connecting failed or the connection dropped.
    static func connecting(_ error: any Error) -> String {
        guard let error = error as? PrinterError else { return error.localizedDescription }
        switch error {
        case .invalidURL:
            return String(localized: "That isn't a printer address. Check it in Settings › Printers.")
        case .unauthorized:
            return String(localized: "The printer turned down Thingforge's API key. Enter a new key for it in Settings › Printers.")
        case .notConnected, .connectionClosed, .timeout, .transport:
            return String(localized: "Thingforge can't reach the printer. Check that it's on and on the same network as this device, and that its address in Settings › Printers is right, then try again.")
        default:
            return explained(error)
        }
    }

    /// Sending a file without starting it.
    static func uploading(_ error: any Error) -> String {
        guard let error = error as? PrinterError else { return error.localizedDescription }
        return String(localized: "Nothing was sent. \(explained(error))")
    }

    /// Upload and print: says whether the file reached the printer and nothing started.
    static func starting(_ error: any Error) -> String {
        guard let error = error as? PrintStartError else {
            return (error as? PrinterError).map(explained) ?? error.localizedDescription
        }
        switch error {
        case .uploadFailed(let reason):
            return String(localized: "Nothing was sent and nothing started. \(explained(reason))")
        case .noLongerReady(let issue, let path):
            return String(localized: "Nothing started: \(notReady(issue)) The file is on the printer as \(path); start it from the printer once it's ready, or check again here.")
        case .startFailed(let reason, let path):
            return String(localized: "The file is on the printer as \(path), but the print didn't start. \(explained(reason)) You can start it from the printer once it's ready.")
        }
    }

    /// One error and the step that usually fixes it.
    static func explained(_ error: PrinterError) -> String {
        switch error {
        case .invalidURL:
            String(localized: "That isn't a printer address. Check it in Settings › Printers.")
        case .notConnected, .connectionClosed, .transport:
            String(localized: "The connection to the printer dropped. Check that it's on and on the same network, then try again.")
        case .timeout:
            String(localized: "The printer didn't answer in time. It may be busy or out of reach; try again in a moment.")
        case .unauthorized:
            String(localized: "The printer turned down Thingforge's API key. Enter a new key for it in Settings › Printers.")
        case .checksumMismatch:
            String(localized: "The file arrived damaged on the way. Send it again.")
        case .http(413, _), .http(507, _):
            String(localized: "The printer has no room for the file. Delete old files on the printer, then send it again.")
        case .http(let status, _):
            String(localized: "The printer's host answered with an error (HTTP \(status)). Try again; if it keeps happening, restart the host.")
        case .rpc(_, let message):
            String(localized: "The printer's host reported: \(message). Check the printer, then try again.")
        case .notAllowed(let message):
            String(localized: "The printer refused: \(message). Check the printer's screen or web interface, then try again.")
        case .unsupported:
            String(localized: "This printer's connection can't do that. Export the file to Files or an SD card instead.")
        case .denied:
            String(localized: "The request was turned down on the printer.")
        case .decoding:
            String(localized: "The printer's host answered in a way Thingforge doesn't understand. Check that its software is up to date.")
        case .cancelled:
            String(localized: "Cancelled.")
        }
    }

    private static func notReady(_ issue: PreflightCheck.Issue) -> String {
        switch issue {
        case .notConnected: String(localized: "the connection to the printer dropped.")
        case .busy(.paused): String(localized: "a print is paused on the printer.")
        case .busy: String(localized: "the printer started something else.")
        case .firmware(let state): state.message.map { String(localized: "the printer isn't ready (\($0)).") }
            ?? String(localized: "the printer's firmware isn't ready.")
        default: String(localized: "the printer is no longer ready.")
        }
    }
}
