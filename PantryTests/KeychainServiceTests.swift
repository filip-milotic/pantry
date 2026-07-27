import Testing
@testable import Pantry

/// Each test uses its own account key. Swift Testing runs tests in parallel,
/// and a shared key means they delete each other's data mid-flight — which
/// shows up as one test passing and failing across consecutive runs.
struct KeychainServiceTests {

    @Test func savingThenLoadingReturnsTheValue() {
        let key = "pantry.test.roundtrip"
        KeychainService.delete(key: key)
        KeychainService.save(key: key, value: "AIzaTESTVALUE")
        #expect(KeychainService.load(key: key) == "AIzaTESTVALUE")
        KeychainService.delete(key: key)
    }

    @Test func savingTwiceOverwritesRatherThanFailing() {
        let key = "pantry.test.overwrite"
        KeychainService.delete(key: key)
        KeychainService.save(key: key, value: "first")
        KeychainService.save(key: key, value: "second")
        #expect(KeychainService.load(key: key) == "second")
        KeychainService.delete(key: key)
    }

    @Test func loadingAnAbsentKeyReturnsNil() {
        let key = "pantry.test.absent"
        KeychainService.delete(key: key)
        #expect(KeychainService.load(key: key) == nil)
    }

    @Test func deletingIsSafeWhenNothingIsStored() {
        let key = "pantry.test.doubledelete"
        KeychainService.delete(key: key)
        KeychainService.delete(key: key)
        #expect(KeychainService.load(key: key) == nil)
    }
}
