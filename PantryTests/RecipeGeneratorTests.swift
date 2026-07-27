import Foundation
import Testing
@testable import Pantry

struct RecipeGeneratorTests {

    private func token(_ name: String, days: Int) -> PantryToken {
        PantryToken(name: name, category: "Other", daysUntilExpiry: days)
    }

    @Test func promptTokensPutExpiringItemsFirst() {
        let tokens = [token("Ost", days: 40), token("Spenat", days: 1), token("Mjölk", days: 3)]
        let ordered = RecipeGenerator.promptTokens(from: tokens)
        #expect(ordered.first == "Spenat")
    }

    @Test func promptTokensAreCappedAtTwentyFive() {
        let tokens = (0..<60).map { token("Vara \($0)", days: $0) }
        #expect(RecipeGenerator.promptTokens(from: tokens).count == 25)
    }

    @Test func cappingKeepsTheMostUrgentItems() {
        var tokens = (0..<40).map { token("Gammal \($0)", days: 100) }
        tokens.append(token("Brådskande", days: 0))
        #expect(RecipeGenerator.promptTokens(from: tokens).contains("Brådskande"))
    }

    @Test func decodesGeneratedRecipesFromJSON() throws {
        let raw = """
        {"recipes":[{"name":"Spenatpaj","blurb":"God paj.","ingredients":["spenat","ost"],
        "steps":["Sätt ugnen på 200 grader.","Grädda i 25 minuter."],"cookingTime":45}]}
        """
        let recipes = try RecipeGenerator.decodeGenerated(raw)
        #expect(recipes.count == 1)

        let recipe = try #require(recipes.first)
        #expect(recipe.name.sv == "Spenatpaj")
        #expect(recipe.isGenerated)
        #expect(recipe.steps.sv.count == 2)
        #expect(recipe.ingredients.map(\.sv) == ["spenat", "ost"])
    }

    @Test func decodingToleratesCodeFences() throws {
        let raw = """
        ```json
        {"recipes":[{"name":"A","blurb":"B","ingredients":["c"],"steps":["d"],"cookingTime":5}]}
        ```
        """
        #expect(try RecipeGenerator.decodeGenerated(raw).count == 1)
    }

    @Test func decodingGarbageThrows() {
        #expect(throws: (any Error).self) {
            try RecipeGenerator.decodeGenerated("not json at all")
        }
    }

    @Test func generatedRecipesCarryTheSameTextInBothLanguageSlots() throws {
        // A model answers in one language; both slots hold that answer so the
        // rest of the app can treat generated and bundled recipes identically.
        let raw = """
        {"recipes":[{"name":"Soup","blurb":"Warm.","ingredients":["carrot"],"steps":["Boil."],"cookingTime":20}]}
        """
        let recipe = try #require(try RecipeGenerator.decodeGenerated(raw).first)
        #expect(recipe.name.sv == recipe.name.en)
        #expect(recipe.name.en == "Soup")
    }

    @Test func decodesStepsPayload() throws {
        #expect(try RecipeGenerator.decodeSteps("{\"steps\":[\"Ett.\",\"Två.\"]}") == ["Ett.", "Två."])
    }
}
