import Foundation
import Security

/// Small wrapper over the keychain for the single secret this app holds: the
/// user's own AI provider key. Deliberately silent on failure — a keychain that
/// refuses to store the key degrades the AI tiers, and callers already handle a
/// missing key, so there is nothing useful to surface.
enum KeychainService {

    private static let service = "pantry.ai"

    private static func query(_ key: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key
        ]
    }

    static func save(key: String, value: String) {
        guard let data = value.data(using: .utf8) else { return }

        // Overwrite rather than fail with errSecDuplicateItem.
        SecItemDelete(query(key) as CFDictionary)

        var attributes = query(key)
        attributes[kSecValueData as String] = data
        // Readable only on this device, and only once unlocked after first boot.
        attributes[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(attributes as CFDictionary, nil)
    }

    static func load(key: String) -> String? {
        var attributes = query(key)
        attributes[kSecReturnData as String] = true
        attributes[kSecMatchLimit as String] = kSecMatchLimitOne

        var result: CFTypeRef?
        guard SecItemCopyMatching(attributes as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func delete(key: String) {
        SecItemDelete(query(key) as CFDictionary)
    }
}
