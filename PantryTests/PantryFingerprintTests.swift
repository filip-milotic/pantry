import Testing
@testable import Pantry

struct PantryFingerprintTests {

    private func token(_ name: String, days: Int) -> PantryToken {
        PantryToken(name: name, category: "Other", daysUntilExpiry: days)
    }

    @Test func reorderingThePantryDoesNotChangeTheFingerprint() {
        let a = [token("Mjölk", days: 2), token("Ost", days: 9)]
        let b = [token("Ost", days: 9), token("Mjölk", days: 2)]
        #expect(PantryFingerprint.value(for: a) == PantryFingerprint.value(for: b))
    }

    @Test func aDayPassingWithinTheSameBucketDoesNotChangeIt() {
        // 5 and 7 days are both the same urgency bucket.
        let a = [token("Mjölk", days: 5)]
        let b = [token("Mjölk", days: 7)]
        #expect(PantryFingerprint.value(for: a) == PantryFingerprint.value(for: b))
    }

    @Test func crossingIntoANewUrgencyBucketChangesIt() {
        let a = [token("Mjölk", days: 5)]
        let b = [token("Mjölk", days: 2)]
        #expect(PantryFingerprint.value(for: a) != PantryFingerprint.value(for: b))
    }

    @Test func addingAnItemChangesIt() {
        let a = [token("Mjölk", days: 2)]
        let b = [token("Mjölk", days: 2), token("Ost", days: 2)]
        #expect(PantryFingerprint.value(for: a) != PantryFingerprint.value(for: b))
    }

    @Test func anEmptyPantryHasAStableFingerprint() {
        #expect(PantryFingerprint.value(for: []) == PantryFingerprint.value(for: []))
        #expect(!PantryFingerprint.value(for: []).isEmpty)
    }
}
