import Foundation
import Testing
@testable import Pantry

/// One file on disk, shared by every case — so these run in sequence rather
/// than overwriting each other.
@Suite(.serialized)
struct SuggestionCacheTests {

    private func recipe(_ name: String) -> Recipe {
        Recipe(
            name: LocalizedText(sv: name, en: name),
            blurb: LocalizedText(sv: "", en: ""),
            ingredients: [RecipeIngredient(sv: "ost", en: "cheese")],
            cookingTime: 10,
            isGenerated: true
        )
    }

    @Test func writingThenReadingReturnsTheSamePayload() throws {
        SuggestionCache.clear()
        SuggestionCache.write(fingerprint: "abc", recipes: [recipe("Paj")])

        let loaded = try #require(SuggestionCache.read())
        #expect(loaded.fingerprint == "abc")
        #expect(loaded.recipes.count == 1)
        #expect(loaded.recipes.first?.name.sv == "Paj")
        SuggestionCache.clear()
    }

    @Test func generatedFlagSurvivesTheRoundTrip() throws {
        SuggestionCache.clear()
        SuggestionCache.write(fingerprint: "abc", recipes: [recipe("Paj")])
        let loaded = try #require(SuggestionCache.read())
        #expect(loaded.recipes.first?.isGenerated == true)
        SuggestionCache.clear()
    }

    @Test func readingAnEmptyCacheReturnsNil() {
        SuggestionCache.clear()
        #expect(SuggestionCache.read() == nil)
    }

    @Test func writingReplacesTheEarlierEntry() throws {
        SuggestionCache.clear()
        SuggestionCache.write(fingerprint: "one", recipes: [recipe("A")])
        SuggestionCache.write(fingerprint: "two", recipes: [recipe("B")])

        let loaded = try #require(SuggestionCache.read())
        #expect(loaded.fingerprint == "two")
        #expect(loaded.recipes.count == 1)
        #expect(loaded.recipes.first?.name.sv == "B")
        SuggestionCache.clear()
    }

    @Test func stepsCanBeStoredAgainstARecipeAndReadBack() throws {
        SuggestionCache.clear()
        let paj = recipe("Paj")
        SuggestionCache.write(fingerprint: "abc", recipes: [paj])
        SuggestionCache.writeSteps(["Steg ett."], for: paj.id)

        let loaded = try #require(SuggestionCache.read())
        #expect(loaded.steps[paj.id.uuidString] == ["Steg ett."])
        SuggestionCache.clear()
    }
}
