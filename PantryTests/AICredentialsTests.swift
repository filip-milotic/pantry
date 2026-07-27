import Foundation
import Testing
@testable import Pantry

/// These share one keychain account and one UserDefaults key by definition —
/// AICredentials is a singleton over fixed storage — so the suite is
/// serialized rather than racing itself.
@Suite(.serialized)
struct AICredentialsTests {

    private func reset() {
        KeychainService.delete(key: AICredentials.keychainKey)
        UserDefaults.standard.removeObject(forKey: AICredentials.legacyDefaultsKey)
    }

    @Test func storesAndReadsBackAKey() {
        reset()
        AICredentials.store("AIzaABC")
        #expect(AICredentials.apiKey == "AIzaABC")
        reset()
    }

    @Test func absentKeyReadsAsEmpty() {
        reset()
        #expect(AICredentials.apiKey.isEmpty)
    }

    @Test func migratesAnExistingDefaultsValueAndClearsIt() {
        reset()
        UserDefaults.standard.set("sk-legacy", forKey: AICredentials.legacyDefaultsKey)

        AICredentials.migrateFromDefaultsIfNeeded()

        #expect(AICredentials.apiKey == "sk-legacy")
        #expect(UserDefaults.standard.string(forKey: AICredentials.legacyDefaultsKey) == nil)
        reset()
    }

    @Test func migrationDoesNotOverwriteAKeyAlreadyInTheKeychain() {
        reset()
        AICredentials.store("AIzaCURRENT")
        UserDefaults.standard.set("sk-stale", forKey: AICredentials.legacyDefaultsKey)

        AICredentials.migrateFromDefaultsIfNeeded()

        #expect(AICredentials.apiKey == "AIzaCURRENT")
        reset()
    }

    @Test func clearingRemovesTheKey() {
        reset()
        AICredentials.store("AIzaABC")
        AICredentials.clear()
        #expect(AICredentials.apiKey.isEmpty)
    }
}
