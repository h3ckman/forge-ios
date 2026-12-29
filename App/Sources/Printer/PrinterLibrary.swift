// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Observation
import PrinterKit

/// The saved printers (forge D-39) and which one the Printer tab shows. Records live in
/// the app's defaults as PrinterKit's JSON; API keys live in the Keychain by record id.
@MainActor @Observable
final class PrinterLibrary {
    static let shared = PrinterLibrary()

    /// Defaults keys: the records, and the single printer saved by earlier versions.
    static let recordsKey = "printer.records"
    static let legacyConnectorKey = "printer.connector"
    static let legacyAddressKey = "printer.url"

    private(set) var list: PrinterRecords
    private let defaults: UserDefaults

    var records: [PrinterRecord] { list.records }
    var selected: PrinterRecord? { list.selected }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        list = Self.load(from: defaults)
    }

    /// An in-memory library (previews).
    init(records: [PrinterRecord], selectedID: UUID? = nil) {
        defaults = UserDefaults(suiteName: "forge.preview.\(UUID().uuidString)") ?? .standard
        list = PrinterRecords(records: records, selectedID: selectedID)
    }

    /// Saves a printer. A changed API key is stored in the Keychain and marks the
    /// connection as changed, so the Printer tab reconnects with it.
    func save(_ record: PrinterRecord, apiKey: String? = nil) {
        var record = record
        if let apiKey {
            let old = PrinterKeychain.apiKey(for: record.id) ?? ""
            if apiKey != old {
                PrinterKeychain.setAPIKey(apiKey, for: record.id)
                record.connection.credentialsChanged = Date()
            }
        }
        list.save(record)
        persist()
    }

    func remove(_ id: UUID) {
        PrinterKeychain.setAPIKey(nil, for: id)
        PrinterPhotos.delete(for: id)
        list.remove(id)
        persist()
    }

    func select(_ id: UUID?) {
        list.select(id)
        persist()
    }

    /// Fills the printer's empty machine fields from what its connection reports.
    func propose(from identity: PrinterIdentity, for id: UUID) {
        guard list.propose(.proposed(from: identity), for: id) else { return }
        persist()
    }

    /// Keeps which of the slicer's printers to slice for, by name.
    /// - Parameter slicer: the id of a slicer other than the default one.
    func setProfile(_ name: String, slicer: String? = nil, for id: UUID) {
        guard var record = records.first(where: { $0.id == id }) else { return }
        let before = record.machine
        record.machine.setProfile(name, slicer: slicer)
        guard record.machine != before else { return }
        list.save(record)
        persist()
    }

    func apiKey(for id: UUID) -> String { PrinterKeychain.apiKey(for: id) ?? "" }

    private func persist() {
        guard let data = try? list.encoded() else { return }
        defaults.set(data, forKey: Self.recordsKey)
    }

    /// Saved records; else the single printer of earlier versions, migrated once (its key
    /// moves to the new record, and the old keys are removed); else none.
    private static func load(from defaults: UserDefaults) -> PrinterRecords {
        if let data = defaults.data(forKey: recordsKey), let list = try? PrinterRecords.decoded(from: data) {
            return list
        }
        let connector = defaults.string(forKey: legacyConnectorKey) ?? ""
        let address = defaults.string(forKey: legacyAddressKey) ?? ""
        guard let migrated = PrinterRecords.migrating(legacyConnector: connector, legacyAddress: address, name: address) else {
            return PrinterRecords()
        }
        if let record = migrated.selected {
            PrinterKeychain.migrateLegacyKey(connector: connector, address: address, to: record.id)
        }
        if let data = try? migrated.encoded() {
            defaults.set(data, forKey: recordsKey)
            defaults.removeObject(forKey: legacyConnectorKey)
            defaults.removeObject(forKey: legacyAddressKey)
        }
        return migrated
    }
}
