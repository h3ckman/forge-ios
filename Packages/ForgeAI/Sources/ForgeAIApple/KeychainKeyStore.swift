// SPDX-License-Identifier: MPL-2.0
import ForgeAI
import Foundation

/// Whether this platform has the Apple-only providers. Also gives the module a symbol on
/// platforms where everything else compiles away, which an empty static library can't have.
public let hasAppleProviders: Bool = {
    #if canImport(FoundationModels) && canImport(Security)
    true
    #else
    false
    #endif
}()

#if canImport(Security)
import Security

/// API keys in the Keychain, one generic password per provider. Readable only while the
/// device is unlocked, never synced to iCloud or restored to another device.
public struct KeychainKeyStore: APIKeyStore {
    public let service: String

    public init(service: String = "app.forge.ai.api-keys") { self.service = service }

    private func query(_ provider: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: provider,
         kSecAttrSynchronizable as String: kCFBooleanFalse!]
    }

    public func key(for provider: String) throws -> String? {
        var q = query(provider)
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        let status = SecItemCopyMatching(q as CFDictionary, &item)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = item as? Data else { throw KeychainError(status: status) }
        return String(decoding: data, as: UTF8.self)
    }

    public func setKey(_ key: String, for provider: String) throws {
        SecItemDelete(query(provider) as CFDictionary)
        var q = query(provider)
        q[kSecValueData as String] = Data(key.utf8)
        q[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        let status = SecItemAdd(q as CFDictionary, nil)
        guard status == errSecSuccess else { throw KeychainError(status: status) }
    }

    public func removeKey(for provider: String) throws {
        let status = SecItemDelete(query(provider) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw KeychainError(status: status) }
    }
}

public struct KeychainError: Error, CustomStringConvertible {
    public let status: OSStatus
    public var description: String { "Keychain error \(status)" }
}
#endif
