import CryptoKit
import Foundation

/// Identifies "the pantry as the generator saw it", so cached AI suggestions
/// can be reused until something meaningful changes.
///
/// SHA256 rather than `Hasher`: Swift's hashing is seeded per process, so a
/// `Hasher`-based fingerprint would differ on every cold launch and regenerate
/// suggestions — and spend the user's API credits — every single time.
enum PantryFingerprint {

    /// Days bucketed by urgency, so an ordinary day passing does not
    /// invalidate the cache but crossing into "expires tomorrow" does.
    private static func bucket(_ days: Int) -> Int {
        switch days {
        case ..<1:   return 0
        case 1...2:  return 1
        case 3...4:  return 2
        case 5...7:  return 3
        default:     return 4
        }
    }

    static func value(for tokens: [PantryToken]) -> String {
        // Sorted so pantry order never matters; language included because the
        // cached recipes are localised text.
        let parts = tokens
            .map { "\($0.name.lowercased())#\(bucket($0.daysUntilExpiry))" }
            .sorted()
            .joined(separator: "|")

        let payload = "\(S.isSv ? "sv" : "en")::\(parts)"
        let digest = SHA256.hash(data: Data(payload.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}
