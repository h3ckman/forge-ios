// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Security
import PrinterKit

/// The connectors the app offers (forge D-39). Only this file and the printer forms name
/// connectors; the Printer tab asks the connection for capabilities.
enum PrinterConnectors {
    /// What a person can pick when adding a printer by hand.
    static let offered: [ConnectorID] = [.moonraker, .octoPrint]

    static func needsAPIKey(_ connector: ConnectorID) -> Bool { connector == .octoPrint }

    static func title(_ connector: ConnectorID) -> String {
        switch connector {
        case .moonraker: String(localized: "Klipper (Moonraker)")
        case .octoPrint: String(localized: "OctoPrint")
        case .export: String(localized: "Export")
        case .demo: String(localized: "Simulated (demo mode)")
        default: connector.rawValue
        }
    }

    static func footer(_ connector: ConnectorID) -> String {
        switch connector {
        case .moonraker: String(localized: "Any Klipper printer with Moonraker: stock Klipper printers, or a printer with a Raspberry Pi.")
        case .octoPrint: String(localized: "A printer connected to OctoPrint.")
        default: ""
        }
    }

    /// A saved address as people read it: the host or IP, with the port only when it isn't
    /// a usual one, and no scheme, path or interface scope (`%en0`).
    static func displayAddress(_ address: String) -> String {
        var text = address.trimmingCharacters(in: .whitespaces)
        if let scheme = text.range(of: "://") { text = String(text[scheme.upperBound...]) }
        if let slash = text.firstIndex(of: "/") { text = String(text[..<slash]) }
        var host = text, port: String?
        if text.hasPrefix("["), let close = text.firstIndex(of: "]") {
            host = String(text[...close])
            let rest = text[text.index(after: close)...]
            if rest.hasPrefix(":") { port = String(rest.dropFirst()) }
        } else if text.filter({ $0 == ":" }).count == 1, let colon = text.firstIndex(of: ":") {
            host = String(text[..<colon])
            port = String(text[text.index(after: colon)...])
        }
        host = DiscoveredPrinter.plainHost(host)
        guard let port, !["", "80", "443", "7125"].contains(port) else { return host }
        return host.contains(":") ? "[\(host)]:\(port)" : "\(host):\(port)"
    }

    static func placeholder(_ connector: ConnectorID) -> String {
        connector == .octoPrint ? "octopi.local" : "forge-pi.local"
    }

    /// Builds the connection for a saved printer, or the Export connector when there's none.
    /// Throws for an address that isn't one, or an OctoPrint without its API key.
    static func makeConnection(for record: PrinterRecord?, appVersion: String) throws -> any PrinterConnection {
        guard let record else { return ExportConnection(folder: ExportStaging.folder) }
        let address = record.connection.address
        switch record.connection.connector {
        case .moonraker:
            return MoonrakerConnection(configuration: .init(
                endpoint: try PrinterEndpoint(address),
                apiKey: PrinterKeychain.apiKey(for: record.id),
                client: ClientInfo(name: "Thingforge", version: appVersion, url: "https://github.com/h3ckman/forge-ios")
            ))
        case .octoPrint:
            guard let key = PrinterKeychain.apiKey(for: record.id) else {
                throw PrinterError.unauthorized(String(localized: "OctoPrint needs an API key. Add one in Settings › Printers."))
            }
            return OctoPrintConnection(configuration: .init(endpoint: try PrinterEndpoint(address), apiKey: key))
        case .export:
            return ExportConnection(folder: ExportStaging.folder)
        case .demo:
            return DemoPrinter()
        default:
            throw PrinterError.unsupported(String(localized: "Thingforge can't talk to this kind of printer yet."))
        }
    }
}

/// Where exports are staged before the share sheet or a folder picker takes them.
enum ExportStaging {
    static var folder: URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Export", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}

/// API keys per saved printer, in the Keychain only (CLAUDE.md › Secrets).
enum PrinterKeychain {
    private static let service = "forge.printer.api-key"

    static func apiKey(for id: UUID) -> String? { read(account: "record:\(id.uuidString)") }

    @discardableResult
    static func setAPIKey(_ key: String?, for id: UUID) -> Bool { write(key, account: "record:\(id.uuidString)") }

    /// Moves the key saved for the single printer of earlier versions (by connector and
    /// address) to the printer record that replaces it.
    static func migrateLegacyKey(connector: String, address: String, to id: UUID) {
        let legacy = "\(connector.isEmpty ? ConnectorID.moonraker.rawValue : connector):\(address.lowercased())"
        guard let key = read(account: legacy) else { return }
        if write(key, account: "record:\(id.uuidString)") { write(nil, account: legacy) }
    }

    private static func read(account: String) -> String? {
        var query = baseQuery(account)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess, let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    @discardableResult
    private static func write(_ key: String?, account: String) -> Bool {
        SecItemDelete(baseQuery(account) as CFDictionary)
        guard let key, !key.isEmpty else { return true }
        var item = baseQuery(account)
        item[kSecValueData as String] = Data(key.utf8)
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        return SecItemAdd(item as CFDictionary, nil) == errSecSuccess
    }

    private static func baseQuery(_ account: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: account]
    }
}
