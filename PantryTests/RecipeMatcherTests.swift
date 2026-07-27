import Foundation
import Testing
@testable import Pantry

struct RecipeMatcherTests {

    // MARK: Fixtures

    private func ingredient(_ sv: String) -> RecipeIngredient {
        RecipeIngredient(sv: sv, en: sv)
    }

    private func recipe(
        _ name: String,
        _ ingredients: [String],
        cookingTime: Int = 10
    ) -> Recipe {
        Recipe(
            name: LocalizedText(sv: name, en: name),
            blurb: LocalizedText(sv: "", en: ""),
            ingredients: ingredients.map(ingredient),
            cookingTime: cookingTime
        )
    }

    private func token(_ name: String, days: Int, category: String = "Other") -> PantryToken {
        PantryToken(name: name, category: category, daysUntilExpiry: days)
    }

    // MARK: Urgency weights

    @Test func expiredAndTodayWeighTheMost() {
        #expect(token("x", days: -3).urgencyWeight == 4)
        #expect(token("x", days: 0).urgencyWeight == 4)
        #expect(token("x", days: 2).urgencyWeight == 3)
        #expect(token("x", days: 4).urgencyWeight == 2)
        #expect(token("x", days: 7).urgencyWeight == 1)
        #expect(token("x", days: 8).urgencyWeight == 0)
    }

    // MARK: Ingredient matching

    @Test func matchesABrandedProductNameContainingTheIngredient() {
        #expect(RecipeMatcher.matches(ingredient("mjölk"), token("Arla Mellanmjölk 1,5%", days: 2)))
    }

    @Test func doesNotFoldSwedishDiacritics() {
        // "mål" must never match "mal" — folding å/ä/ö changes the word.
        #expect(!RecipeMatcher.matches(ingredient("mal"), token("mål", days: 1)))
        #expect(!RecipeMatcher.matches(ingredient("sas"), token("sås", days: 1)))
    }

    @Test func doesNotMatchOnFragmentsShorterThanThreeCharacters() {
        #expect(!RecipeMatcher.matches(ingredient("ris"), token("is", days: 1)))
    }

    @Test func matchesThroughTheCategoryMap() {
        // The product name says nothing, but its category does.
        #expect(RecipeMatcher.matches(ingredient("mjölk"), token("Favorit", days: 2, category: "Dairy – milk")))
    }

    // MARK: Staples

    @Test func staplesAreNeverCountedAsMissing() throws {
        let suggestions = RecipeMatcher.suggestions(
            recipes: [recipe("Pannkakor", ["mjölk", "salt", "socker", "olja"])],
            tokens: [token("Mjölk", days: 1)]
        )
        let hit = try #require(suggestions.rescue.first)
        #expect(hit.missing.isEmpty)
        #expect(hit.coverage == 1.0)
    }

    // MARK: Bands

    @Test func recipesUsingExpiringFoodLandInTheRescueBand() {
        let result = RecipeMatcher.suggestions(
            recipes: [recipe("Smoothie", ["jordgubbar", "banan"])],
            tokens: [token("Jordgubbar", days: 1), token("Banan", days: 2)]
        )
        #expect(result.rescue.count == 1)
        #expect(result.pantry.isEmpty)
    }

    @Test func recipesUsingOnlyFreshFoodLandInThePantryBand() {
        let result = RecipeMatcher.suggestions(
            recipes: [recipe("Smoothie", ["jordgubbar", "banan"])],
            tokens: [token("Jordgubbar", days: 30), token("Banan", days: 40)]
        )
        #expect(result.rescue.isEmpty)
        #expect(result.pantry.count == 1)
    }

    @Test func theTwoBandsNeverShareARecipe() {
        let recipes = [
            recipe("A", ["jordgubbar", "banan"]),
            recipe("B", ["ost", "bröd"])
        ]
        let result = RecipeMatcher.suggestions(
            recipes: recipes,
            tokens: [token("Jordgubbar", days: 1), token("Banan", days: 20),
                     token("Ost", days: 40), token("Bröd", days: 40)]
        )
        let rescueIDs = Set(result.rescue.map(\.id))
        let pantryIDs = Set(result.pantry.map(\.id))
        #expect(rescueIDs.isDisjoint(with: pantryIDs))
    }

    @Test func rescueBandIsOrderedByUrgencyNotCoverage() {
        // "Akut" has worse coverage but rescues food expiring today.
        let recipes = [
            recipe("Bekväm", ["ost", "bröd"]),
            recipe("Akut", ["spenat", "grädde", "pasta"])
        ]
        let result = RecipeMatcher.suggestions(
            recipes: recipes,
            tokens: [token("Ost", days: 6), token("Bröd", days: 6),
                     token("Spenat", days: 0), token("Grädde", days: 0)]
        )
        #expect(result.rescue.first?.recipe.name.sv == "Akut")
    }

    // MARK: Cutoffs

    @Test func recipesMissingMoreThanThreeIngredientsAreDropped() {
        let result = RecipeMatcher.suggestions(
            recipes: [recipe("Kalas", ["ost", "skinka", "oliver", "kapris", "basilika"])],
            tokens: [token("Ost", days: 1)]
        )
        #expect(result.rescue.isEmpty)
        #expect(result.pantry.isEmpty)
    }

    @Test func recipesMatchingNothingAreDropped() {
        let result = RecipeMatcher.suggestions(
            recipes: [recipe("Okänd", ["tofu", "misopasta"])],
            tokens: [token("Ost", days: 40)]
        )
        #expect(result.pantry.isEmpty)
    }

    @Test func anEmptyPantryProducesEmptyBands() {
        let result = RecipeMatcher.suggestions(
            recipes: [recipe("Smoothie", ["jordgubbar", "banan"])],
            tokens: []
        )
        #expect(result.rescue.isEmpty)
        #expect(result.pantry.isEmpty)
    }

    // MARK: Rescue line

    @Test func rescuedItemsAreDeduplicatedAndTheMostUrgentIsExposed() throws {
        let result = RecipeMatcher.suggestions(
            recipes: [recipe("Sallad", ["spenat", "ost"])],
            tokens: [token("Spenat", days: 1), token("Spenat", days: 1), token("Ost", days: 5)]
        )
        let hit = try #require(result.rescue.first)
        #expect(hit.mostUrgentItem?.name == "Spenat")
    }
}
