import Foundation
import Testing
@testable import Pantry

struct RecipeModelTests {

    private let json = """
    [
      {
        "id": "11111111-0003-0000-0000-000000000000",
        "name": { "sv": "Blåbärspannkakor", "en": "Blueberry pancakes" },
        "description": { "sv": "Fluffiga pannkakor.", "en": "Fluffy pancakes." },
        "ingredients": [
          { "sv": "blåbär", "en": "blueberries" },
          { "sv": "mjölk", "en": "milk" }
        ],
        "steps": { "sv": ["Vispa smeten.", "Grädda."], "en": ["Whisk the batter.", "Fry."] },
        "cookingTime": 20,
        "difficulty": "Enkel"
      },
      { "name": "this entry is malformed" }
    ]
    """

    @Test func decodesAWellFormedRecipe() throws {
        let recipes = try RecipeCatalog.decode(Data(json.utf8))
        #expect(recipes.count == 1)

        let recipe = try #require(recipes.first)
        #expect(recipe.name.sv == "Blåbärspannkakor")
        #expect(recipe.name.en == "Blueberry pancakes")
        #expect(recipe.ingredients.count == 2)
        #expect(recipe.ingredients[0].sv == "blåbär")
        #expect(recipe.steps.sv.count == 2)
        #expect(recipe.cookingTime == 20)
        #expect(recipe.difficulty == .easy)
    }

    @Test func dropsMalformedEntriesRatherThanFailingTheFile() throws {
        // The second entry has no ingredients, steps or times. One bad recipe
        // must never blank the page.
        #expect(try RecipeCatalog.decode(Data(json.utf8)).count == 1)
    }

    @Test func missingDifficultyDefaultsToEasy() throws {
        let minimal = """
        [{ "id": "11111111-0009-0000-0000-000000000000",
           "name": { "sv": "A", "en": "A" },
           "description": { "sv": "B", "en": "B" },
           "ingredients": [{ "sv": "salt", "en": "salt" }],
           "steps": { "sv": ["x"], "en": ["x"] },
           "cookingTime": 5 }]
        """
        let recipe = try #require(try RecipeCatalog.decode(Data(minimal.utf8)).first)
        #expect(recipe.difficulty == .easy)
    }

    @Test func ingredientTokenIsTheLowercasedSwedishName() {
        #expect(RecipeIngredient(sv: "Blåbär", en: "Blueberries").token == "blåbär")
    }
}
