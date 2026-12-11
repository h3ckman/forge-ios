// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Security
import PrinterKit

/// The printer the person set up: which connector and where (forge D-39). Credentials
/// stay in the Keychain. Only this file and the connection form know connector types;
/// the Printer tab asks the connection for capabilities.
struct PrinterSetup: Hashable {
    enum Kind: String, CaseIterable, Identifiable {
        /// Klipper through Moonraker: stock Klipper printers or a Pi.
        case moonraker
        case octoPrint = "octoprint"
        /// No printer on the network: save G-code to Files or an SD card, or share it.
        case export

        var id: String { rawValue }
        var needsAddress: Bool { self != .export }
    }

    /// `@AppStorage` keys.
    static let kindKey = "printer.connector"
    static let addressKey = "printer.url"

    var kind: Kind
    /// Host name, IP address, or URL; empty for export.
    var address: String

    /// The saved setup, or nil when no printer is set up. A saved address without a
    /// kind is a Moonraker printer from before connectors.
    init?(kind rawKind: String, address: String) {
        let kind = Kind(rawValue: rawKind) ?? .moonraker
        guard !kind.needsAddress || !address.isEmpty else { return nil }
        if rawKind.isEmpty, address.isEmpty { return nil }
        self.kind = kind
        self.address = kind.needsAddress ? address : ""
    }

    init(kind: Kind, address: String) {
        self.kind = kind
        self.address = address
    }

    /// Builds the connection. Throws for an address that isn't one, or an OctoPrint
    /// without its API key.
    func makeConnection(appVersion: String) throws -> any PrinterConnection {
        switch kind {
        case .moonraker:
            return MoonrakerConnection(configuration: .init(
                endpoint: try PrinterEndpoint(address),
                apiKey: PrinterKeychain.apiKey(for: self),
                client: ClientInfo(name: "Forge", version: appVersion, url: "https://github.com/h3ckman/forge-ios")
            ))
        case .octoPrint:
            guard let key = PrinterKeychain.apiKey(for: self) else { throw PrinterError.unauthorized("OctoPrint needs an API key. Request one in Settings › Printer.") }
            return OctoPrintConnection(configuration: .init(endpoint: try PrinterEndpoint(address), apiKey: key))
        case .export:
            return ExportConnection(folder: ExportStaging.folder)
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

/// API keys per printer, in the Keychain only (CLAUDE.md › Secrets).
enum PrinterKeychain {
    private static let service = "forge.printer.api-key"

    private static func account(_ setup: PrinterSetup) -> String { "\(setup.kind.rawValue):\(setup.address.lowercased())" }

    static func apiKey(for setup: PrinterSetup) -> String? {
        var query = baseQuery(setup)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess, let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    @discardableResult
    static func setAPIKey(_ key: String?, for setup: PrinterSetup) -> Bool {
        SecItemDelete(baseQuery(setup) as CFDictionary)
        guard let key, !key.isEmpty else { return true }
        var item = baseQuery(setup)
        item[kSecValueData as String] = Data(key.utf8)
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        return SecItemAdd(item as CFDictionary, nil) == errSecSuccess
    }

    private static func baseQuery(_ setup: PrinterSetup) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: account(setup)]
    }
}
