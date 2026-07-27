import Foundation

// MARK: - Localised content

/// A string authored in both languages. Matching always reads `sv`; display
/// reads whichever the user is running.
struct LocalizedText: Codable, Hashable {
    let sv: String
    let en: String

    var resolved: String { S.isSv ? sv : en }
}

struct LocalizedSteps: Codable, Hashable {
    let sv: [String]
    let en: [String]

    var resolved: [String] { S.isSv ? sv : en }

    static let empty = LocalizedSteps(sv: [], en: [])
}

/// Display is localised; `token` is the Swedish form the matcher works in.
struct RecipeIngredient: Codable, Hashable, Identifiable {
    let sv: String
    let en: String

    var id: String { sv }
    var token: String { sv.lowercased() }
    var display: String { S.isSv ? sv : en }
}

// MARK: - Difficulty

enum RecipeDifficulty: String, Codable, CaseIterable {
    case easy = "Enkel"
    case medium = "Medel"
    case advanced = "Avancerad"

    var label: String {
        switch self {
        case .easy:     return S.difficultyEasy
        case .medium:   return S.difficultyMedium
        case .advanced: return S.difficultyAdvanced
        }
    }
}

// MARK: - Recipe

struct Recipe: Codable, Identifiable, Hashable {
    let id: UUID
    let name: LocalizedText
    let blurb: LocalizedText
    let ingredients: [RecipeIngredient]
    let steps: LocalizedSteps
    let cookingTime: Int
    let difficulty: RecipeDifficulty
    /// True for recipes composed by an AI tier. Not part of the bundled JSON.
    var isGenerated: Bool = false

    enum CodingKeys: String, CodingKey {
        case id, name, ingredients, steps, cookingTime, difficulty, isGenerated
        case blurb = "description"
    }

    init(
        id: UUID = UUID(),
        name: LocalizedText,
        blurb: LocalizedText,
        ingredients: [RecipeIngredient],
        steps: LocalizedSteps = .empty,
        cookingTime: Int,
        difficulty: RecipeDifficulty = .easy,
        isGenerated: Bool = false
    ) {
        self.id = id
        self.name = name
        self.blurb = blurb
        self.ingredients = ingredients
        self.steps = steps
        self.cookingTime = cookingTime
        self.difficulty = difficulty
        self.isGenerated = isGenerated
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(UUID.self, forKey: .id)) ?? UUID()
        name = try c.decode(LocalizedText.self, forKey: .name)
        blurb = try c.decode(LocalizedText.self, forKey: .blurb)
        ingredients = try c.decode([RecipeIngredient].self, forKey: .ingredients)
        steps = (try? c.decode(LocalizedSteps.self, forKey: .steps)) ?? .empty
        cookingTime = try c.decode(Int.self, forKey: .cookingTime)
        difficulty = (try? c.decode(RecipeDifficulty.self, forKey: .difficulty)) ?? .easy
        // Absent in the bundled file, present in the suggestion cache — so a
        // generated recipe still reads as generated after a relaunch.
        isGenerated = (try? c.decode(Bool.self, forKey: .isGenerated)) ?? false
    }
}

// MARK: - Pantry snapshot

/// The matcher's view of the pantry — a value type, so ranking logic can be
/// tested without a ModelContainer.
struct PantryToken: Hashable {
    let name: String
    let category: String
    let daysUntilExpiry: Int

    /// How much rescuing this item is worth. Zero beyond a week out.
    var urgencyWeight: Int {
        switch daysUntilExpiry {
        case ..<1:   return 4   // expired or today
        case 1...2:  return 3
        case 3...4:  return 2
        case 5...7:  return 1
        default:     return 0
        }
    }
}

// MARK: - Suggestion

struct RecipeSuggestion: Identifiable, Hashable {
    let recipe: Recipe
    let matched: [RecipeIngredient]
    let missing: [RecipeIngredient]
    let rescuedItems: [PantryToken]
    let rescueScore: Int
    let coverage: Double

    var id: UUID { recipe.id }

    /// The most urgent item this recipe saves, for the card's rescue line.
    var mostUrgentItem: PantryToken? {
        rescuedItems.min { $0.daysUntilExpiry < $1.daysUntilExpiry }
    }
}

// MARK: - AI Tier

enum AITier: String, CaseIterable {
    case localDB            = "localDB"
    case appleIntelligence  = "apple"
    case apiKey             = "apiKey"

    static var current: AITier {
        AITier(rawValue: UserDefaults.standard.string(forKey: "aiTier") ?? "localDB") ?? .localDB
    }
}

// MARK: - Errors

enum RecipeError: LocalizedError {
    case bundleFileNotFound
    case decodingFailed(Error)
    case appleIntelligenceUnavailable
    case apiKeyMissing
    case invalidResponse
    case noRecipeSourceItems

    var errorDescription: String? {
        switch self {
        case .bundleFileNotFound:           return S.recipeFileMissing
        case .decodingFailed(let e):        return S.recipeDecodeFailed(e.localizedDescription)
        case .appleIntelligenceUnavailable: return S.aiTierAppleUnavailable
        case .apiKeyMissing:                return S.apiKeyMissingMessage
        case .invalidResponse:              return S.aiBadResponse
        case .noRecipeSourceItems:          return S.recipesEmptyAllSub
        }
    }
}
