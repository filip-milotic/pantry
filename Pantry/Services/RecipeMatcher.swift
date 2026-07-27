import Foundation

/// Ranks recipes against the pantry. Pure: no state, no I/O, no SwiftData.
/// Everything the product decides about "what should I cook" lives here.
enum RecipeMatcher {

    /// Assumed present in every kitchen, so they never count as missing.
    static let staples: Set<String> = [
        "salt", "peppar", "vatten", "olja", "olivolja", "socker", "vetemjöl", "bakpulver"
    ]

    /// Category names as stored on PantryItem, mapped to the Swedish words a
    /// recipe would use. Lets a product called "Favorit" match "mjölk".
    static let categoryTokens: [String: [String]] = [
        "Berries":          ["bär", "jordgubbar", "hallon", "blåbär"],
        "Other fruit":      ["frukt", "äpple", "banan", "citron", "apelsin"],
        "Leafy greens":     ["sallad", "spenat", "grönsaker", "kål"],
        "Root vegetables":  ["potatis", "morot", "lök", "rotfrukter", "rödbeta"],
        "Dairy – milk":     ["mjölk", "grädde", "yoghurt", "filmjölk"],
        "Dairy – cheese":   ["ost", "fetaost", "parmesan"],
        "Meat":             ["kött", "kyckling", "fläsk", "nötfärs", "bacon", "korv"],
        "Bread":            ["bröd", "toast", "bulle"],
        "Leftovers":        [],
        "Other":            []
    ]

    /// Lowercase only. Diacritic folding would collapse mål/mal and sås/sas,
    /// which are different words — Swedish matching must keep å, ä and ö.
    static func normalise(_ text: String) -> String { text.lowercased() }

    /// Containment in either direction, so "mjölk" matches "Arla Mellanmjölk"
    /// and "Jordgubbar 250g" matches "jordgubbar". Guarded on length, because
    /// two-letter fragments match almost anything.
    private static func contains(_ haystack: String, _ needle: String) -> Bool {
        needle.count >= 3 && haystack.contains(needle)
    }

    static func matches(_ ingredient: RecipeIngredient, _ token: PantryToken) -> Bool {
        let ing = normalise(ingredient.token)
        let name = normalise(token.name)

        if contains(name, ing) || contains(ing, name) { return true }

        return (categoryTokens[token.category] ?? []).contains { categoryWord in
            contains(ing, categoryWord) || contains(categoryWord, ing)
        }
    }

    /// The two bands the Recipes page renders.
    struct Result {
        let rescue: [RecipeSuggestion]
        let pantry: [RecipeSuggestion]
    }

    static func suggestions(
        recipes: [Recipe],
        tokens: [PantryToken],
        maxMissing: Int = 3
    ) -> Result {
        let evaluated = recipes.compactMap { evaluate($0, against: tokens, maxMissing: maxMissing) }

        let rescue = evaluated
            .filter { $0.rescueScore > 0 }
            .sorted {
                if $0.rescueScore != $1.rescueScore { return $0.rescueScore > $1.rescueScore }
                if $0.coverage != $1.coverage { return $0.coverage > $1.coverage }
                return $0.recipe.cookingTime < $1.recipe.cookingTime
            }

        let pantry = evaluated
            .filter { $0.rescueScore == 0 }
            .sorted {
                if $0.coverage != $1.coverage { return $0.coverage > $1.coverage }
                return $0.recipe.cookingTime < $1.recipe.cookingTime
            }

        return Result(rescue: rescue, pantry: pantry)
    }

    /// nil when the recipe fails a cutoff: too much missing, or nothing matched.
    private static func evaluate(
        _ recipe: Recipe,
        against tokens: [PantryToken],
        maxMissing: Int
    ) -> RecipeSuggestion? {
        let required = recipe.ingredients.filter { !staples.contains(normalise($0.token)) }
        guard !required.isEmpty else { return nil }

        var matched: [RecipeIngredient] = []
        var missing: [RecipeIngredient] = []
        var rescued: [PantryToken] = []

        for ingredient in required {
            let hits = tokens.filter { matches(ingredient, $0) }
            if hits.isEmpty {
                missing.append(ingredient)
            } else {
                matched.append(ingredient)
                rescued.append(contentsOf: hits.filter { $0.urgencyWeight > 0 })
            }
        }

        guard !matched.isEmpty, missing.count <= maxMissing else { return nil }

        // A pantry can hold two cartons of the same thing; each item should
        // only be counted once towards the score.
        let uniqueRescued = Array(Set(rescued))

        return RecipeSuggestion(
            recipe: recipe,
            matched: matched,
            missing: missing,
            rescuedItems: uniqueRescued,
            rescueScore: uniqueRescued.reduce(0) { $0 + $1.urgencyWeight },
            coverage: Double(matched.count) / Double(required.count)
        )
    }
}
