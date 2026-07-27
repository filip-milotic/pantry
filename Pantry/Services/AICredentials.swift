import Foundation

/// The one place the user's AI provider key is read or written.
///
/// The key used to live in UserDefaults, which is world-readable to anything
/// that can see the app container and gets swept into unencrypted backups.
/// `migrateFromDefaultsIfNeeded` moves an existing key across once, at launch.
enum AICredentials {

    static let keychainKey = "apiKey"
    static let legacyDefaultsKey = "apiKey"

    static var apiKey: String {
        KeychainService.load(key: keychainKey) ?? ""
    }

    static var hasKey: Bool { !apiKey.isEmpty }

    static func store(_ key: String) {
        KeychainService.save(key: keychainKey, value: key)
    }

    static func clear() {
        KeychainService.delete(key: keychainKey)
    }

    /// Idempotent. A key already in the keychain always wins — a stale
    /// UserDefaults value must never clobber the current one.
    static func migrateFromDefaultsIfNeeded() {
        guard let legacy = UserDefaults.standard.string(forKey: legacyDefaultsKey),
              !legacy.isEmpty else { return }

        if KeychainService.load(key: keychainKey) == nil {
            KeychainService.save(key: keychainKey, value: legacy)
        }
        UserDefaults.standard.removeObject(forKey: legacyDefaultsKey)
    }
}
