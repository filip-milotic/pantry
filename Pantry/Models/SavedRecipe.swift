import Foundation
import SwiftData

/// A recipe the user kept. Deliberately a copy, not a reference: generated
/// recipes vanish on the next regeneration, and surviving that is the whole
/// reason saving exists.
///
/// Every property is non-optional with a default, as CloudKit requires.
@Model
final class SavedRecipe {
    var id: UUID = UUID()
    var nameSv: String = ""
    var nameEn: String = ""
    var blurbSv: String = ""
    var blurbEn: String = ""
    /// Parallel arrays: index i of each is the same ingredient.
    var ingredientsSv: [String] = []
    var ingredientsEn: [String] = []
    var stepsSv: [String] = []
    var stepsEn: [String] = []
    var cookingTime: Int = 0
    var difficultyRaw: String = RecipeDifficulty.easy.rawValue
    var savedDate: Date = Date()
    var isGenerated: Bool = false

    init(recipe: Recipe) {
        self.id = recipe.id
        self.nameSv = recipe.name.sv
        self.nameEn = recipe.name.en
        self.blurbSv = recipe.blurb.sv
        self.blurbEn = recipe.blurb.en
        self.ingredientsSv = recipe.ingredients.map(\.sv)
        self.ingredientsEn = recipe.ingredients.map(\.en)
        self.stepsSv = recipe.steps.sv
        self.stepsEn = recipe.steps.en
        self.cookingTime = recipe.cookingTime
        self.difficultyRaw = recipe.difficulty.rawValue
        self.savedDate = Date()
        self.isGenerated = recipe.isGenerated
    }

    var recipe: Recipe {
        Recipe(
            id: id,
            name: LocalizedText(sv: nameSv, en: nameEn),
            blurb: LocalizedText(sv: blurbSv, en: blurbEn),
            ingredients: zip(ingredientsSv, ingredientsEn).map { RecipeIngredient(sv: $0, en: $1) },
            steps: LocalizedSteps(sv: stepsSv, en: stepsEn),
            cookingTime: cookingTime,
            difficulty: RecipeDifficulty(rawValue: difficultyRaw) ?? .easy,
            isGenerated: isGenerated
        )
    }

    /// Steps arrive later when a recipe was saved from the list without ever
    /// opening the detail view.
    func updateSteps(_ steps: [String], isSwedish: Bool) {
        if isSwedish { stepsSv = steps } else { stepsEn = steps }
    }
}
