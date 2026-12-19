// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import PrinterKit

/// Test Connection in the printer forms: a real connection to the address in the form, opened,
/// asked what it is, and closed again. It reads only; nothing on the printer changes.
enum PrinterConnectionTest: Equatable {
    case untested
    case testing
    /// It answered, with what it reported about itself.
    case reached(PrinterIdentity)
    /// It didn't, and why, with the step that usually fixes it.
    case failed(String)

    /// How long the test waits for an answer.
    static let patience: Duration = .seconds(15)

    /// Connects to the printer in `draft`, saved or not, with the key typed in the form.
    @MainActor static func run(_ draft: PrinterDraft, id: UUID) async -> PrinterConnectionTest {
        let connection: any PrinterConnection
        do {
            connection = try self.connection(for: draft, id: id)
        } catch {
            return .failed(PrinterErrorText.connecting(error))
        }
        do {
            let identity = try await withThrowingTaskGroup(of: PrinterIdentity.self) { group in
                group.addTask {
                    try await connection.connect()
                    return await connection.identity
                }
                group.addTask {
                    try await Task.sleep(for: patience)
                    throw PrinterError.timeout(method: "connect")
                }
                defer { group.cancelAll() }
                guard let first = try await group.next() else { throw PrinterError.timeout(method: "connect") }
                return first
            }
            await connection.disconnect()
            return .reached(identity)
        } catch is CancellationError {
            await connection.disconnect()
            return .untested
        } catch {
            await connection.disconnect()
            return .failed(PrinterErrorText.connecting(error))
        }
    }

    /// The connection the form describes. OctoPrint's key comes from the form, since a new
    /// printer's isn't in the Keychain yet; the rest is built as the Printer tab builds it.
    @MainActor private static func connection(for draft: PrinterDraft, id: UUID) throws -> any PrinterConnection {
        let record = draft.record(id: id)
        if draft.connector == .octoPrint {
            return OctoPrintConnection(configuration: .init(endpoint: try PrinterEndpoint(record.connection.address),
                                                            apiKey: draft.apiKey))
        }
        return try PrinterConnectors.makeConnection(for: record, appVersion: PrinterStore.appVersion)
    }
}
