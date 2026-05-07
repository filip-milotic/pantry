import Foundation

// MARK: - Difficulty

enum RecipeDifficulty: String, Codable, CaseIterable {
    case easy = "Enkel"
    case medium = "Medel"
    case advanced = "Avancerad"

    var color: String {
        switch self {
        case .easy:     return "expiryGood"
        case .medium:   return "expiryWarning"
        case .advanced: return "expiryCritical"
        }
    }
}

// MARK: - Recipe

struct Recipe: Codable, Identifiable {
    let id: UUID
    let name: String
    let ingredients: [String]
    let description: String
    let cookingTime: Int
    let difficulty: RecipeDifficulty

    init(id: UUID = UUID(), name: String, ingredients: [String], description: String, cookingTime: Int, difficulty: RecipeDifficulty) {
        self.id = id
        self.name = name
        self.ingredients = ingredients
        self.description = description
        self.cookingTime = cookingTime
        self.difficulty = difficulty
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(UUID.self, forKey: .id)) ?? UUID()
        name = try c.decode(String.self, forKey: .name)
        ingredients = try c.decode([String].self, forKey: .ingredients)
        description = try c.decode(String.self, forKey: .description)
        cookingTime = try c.decode(Int.self, forKey: .cookingTime)
        difficulty = (try? c.decode(RecipeDifficulty.self, forKey: .difficulty)) ?? .easy
    }
}

// MARK: - Suggestion

struct RecipeSuggestion: Identifiable {
    let id = UUID()
    let recipe: Recipe
    let matchedIngredients: Set<String>
    let missingIngredients: [String]

    var matchScore: Int { matchedIngredients.count }
}

// MARK: - AI Tier

enum AITier: String, CaseIterable {
    case localDB            = "localDB"
    case appleIntelligence  = "appleIntelligence"
    case apiKey             = "apiKey"
}

enum RecipeIngredientScope: String, CaseIterable {
    case expiringOnly = "expiringOnly"
    case allPantryItems = "allPantryItems"
}

// MARK: - Errors

enum RecipeError: LocalizedError {
    case bundleFileNotFound
    case decodingFailed(Error)
    case appleIntelligenceUnavailable
    case apiKeyMissing
    case networkError(Error)
    case invalidResponse
    case noRecipeSourceItems
    case noMatchingRecipes
    case apiError(String)

    var errorDescription: String? {
        switch self {
        case .bundleFileNotFound:        return "Receptfilen saknas i appen."
        case .decodingFailed(let e):     return "Kunde inte läsa recept: \(e.localizedDescription)"
        case .appleIntelligenceUnavailable: return "Apple Intelligence är inte tillgänglig på den här enheten."
        case .apiKeyMissing:             return "Ingen API-nyckel har sparats."
        case .networkError(let e):       return "Nätverksfel: \(e.localizedDescription)"
        case .invalidResponse:           return "Oväntat svar från AI-tjänsten."
        case .noRecipeSourceItems:       return "Det finns inga varor att använda för receptförslag."
        case .noMatchingRecipes:         return "Inga recept i den lokala databasen matchade dina varor."
        case .apiError(let message):     return message
        }
    }
}
