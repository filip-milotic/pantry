import Foundation
import Testing
@testable import Pantry

struct RecipeContentTests {

    /// Dishes whose Swedish and English names are legitimately identical.
    /// Anything else matching in both languages is an untranslated entry.
    private let sameInBothLanguages: Set<String> = ["Coleslaw"]

    private func loadShipped() throws -> [Recipe] {
        let url = try #require(Bundle.main.url(forResource: "recipes", withExtension: "json"))
        return try RecipeCatalog.decode(Data(contentsOf: url))
    }

    @Test func allFortyEightRecipesDecode() throws {
        #expect(try loadShipped().count == 48)
    }

    @Test func noRecipeIsHalfTranslated() throws {
        for recipe in try loadShipped() {
            #expect(!recipe.name.sv.isEmpty, "\(recipe.name.sv) has no Swedish name")
            #expect(!recipe.name.en.isEmpty, "\(recipe.name.sv) has no English name")
            #expect(!recipe.blurb.sv.isEmpty, "\(recipe.name.sv) has no Swedish blurb")
            #expect(!recipe.blurb.en.isEmpty, "\(recipe.name.sv) has no English blurb")

            if !sameInBothLanguages.contains(recipe.name.sv) {
                #expect(recipe.name.sv != recipe.name.en, "\(recipe.name.sv) looks untranslated")
            }
        }
    }

    @Test func everyRecipeHasStepsInBothLanguages() throws {
        for recipe in try loadShipped() {
            #expect(recipe.steps.sv.count >= 2, "\(recipe.name.sv) has too few Swedish steps")
            #expect(recipe.steps.en.count == recipe.steps.sv.count,
                    "\(recipe.name.sv) has mismatched step counts")
        }
    }

    @Test func everyIngredientIsTranslated() throws {
        for recipe in try loadShipped() {
            #expect(!recipe.ingredients.isEmpty, "\(recipe.name.sv) has no ingredients")
            for ingredient in recipe.ingredients {
                #expect(!ingredient.sv.isEmpty && !ingredient.en.isEmpty,
                        "\(recipe.name.sv) has an untranslated ingredient")
            }
        }
    }

    @Test func recipeIDsAreUnique() throws {
        let recipes = try loadShipped()
        #expect(Set(recipes.map(\.id)).count == recipes.count)
    }

    @Test func cookingTimesAreSane() throws {
        for recipe in try loadShipped() {
            #expect(recipe.cookingTime > 0 && recipe.cookingTime <= 240,
                    "\(recipe.name.sv) has an implausible cooking time")
        }
    }
}
