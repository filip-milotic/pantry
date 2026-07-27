import Testing
@testable import Pantry

struct SmokeTests {
    @Test func testTargetCanSeeTheAppModule() {
        #expect(PantryShared.appGroupID == "group.pantry.shared")
    }
}
