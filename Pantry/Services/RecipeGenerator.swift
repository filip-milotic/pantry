import Foundation

/// Routes recipe generation across the AI tiers, mirroring
/// `AIExtractionService.interpret`. There is no offline fallback tier: local
/// matches already fill the page, so a failure here means "no extra
/// suggestions", never an empty screen.
struct RecipeGenerator {

    /// Keeps prompts bounded on a large pantry.
    static let promptTokenCap = 25

    private var tier: AITier { AITier.current }
    private var apiKey: String { AICredentials.apiKey }
    private var language: String { S.isSv ? "Swedish" : "English" }

    // MARK: Prompt shaping

    /// Most urgent first, capped — so truncation never drops the items the
    /// whole feature exists to rescue.
    static func promptTokens(from tokens: [PantryToken]) -> [String] {
        tokens
            .sorted { $0.daysUntilExpiry < $1.daysUntilExpiry }
            .prefix(promptTokenCap)
            .map(\.name)
    }

    private func suggestionPrompt(_ ingredients: [String], userPrompt: String?) -> String {
        var text = """
        \(FoundationModelsInference.recipeInstructions)

        Answer in \(language). Reply with JSON only, no prose and no code fences, \
        shaped exactly like:
        {"recipes":[{"name":"Spenatpaj","blurb":"En kort beskrivning.",\
        "ingredients":["spenat","ost"],"steps":["Steg ett.","Steg två."],"cookingTime":45}]}

        Ingredients available:
        \(ingredients.joined(separator: ", "))
        """
        if let userPrompt, !userPrompt.isEmpty {
            text += "\n\nThe cook also asked for: \(userPrompt)"
        }
        return text
    }

    // MARK: Suggestions

    func generateSuggestions(from tokens: [PantryToken], prompt: String? = nil) async throws -> [Recipe] {
        guard !tokens.isEmpty else { throw RecipeError.noRecipeSourceItems }
        let ingredients = Self.promptTokens(from: tokens)

        switch tier {
        case .localDB:
            return []

        case .appleIntelligence:
            guard FoundationModelsInference.isAvailable else {
                throw RecipeError.appleIntelligenceUnavailable
            }
            let output = try await FoundationModelsInference()
                .generateRecipes(fromIngredients: ingredients, prompt: prompt, language: language)
            return output.recipes.map { Self.recipe(from: $0) }

        case .apiKey:
            guard !apiKey.isEmpty else { throw RecipeError.apiKeyMissing }
            let raw = try await AIClient(apiKey: apiKey)
                .complete(suggestionPrompt(ingredients, userPrompt: prompt))
            return try Self.decodeGenerated(raw)
        }
    }

    // MARK: Steps

    func steps(for recipe: Recipe) async throws -> [String] {
        // Bundled recipes already carry steps; nothing to generate.
        if !recipe.steps.resolved.isEmpty { return recipe.steps.resolved }

        let ingredients = recipe.ingredients.map(\.display)

        switch tier {
        case .localDB:
            throw RecipeError.appleIntelligenceUnavailable

        case .appleIntelligence:
            guard FoundationModelsInference.isAvailable else {
                throw RecipeError.appleIntelligenceUnavailable
            }
            return try await FoundationModelsInference().generateSteps(
                forRecipeNamed: recipe.name.resolved,
                ingredients: ingredients,
                language: language
            )

        case .apiKey:
            guard !apiKey.isEmpty else { throw RecipeError.apiKeyMissing }
            let prompt = """
            Answer in \(language). Reply with JSON only, no prose and no code fences, \
            shaped exactly like: {"steps":["Steg ett.","Steg två."]}

            Write the cooking steps for "\(recipe.name.resolved)", \
            using: \(ingredients.joined(separator: ", ")).
            """
            let raw = try await AIClient(apiKey: apiKey).complete(prompt)
            return try Self.decodeSteps(raw)
        }
    }

    // MARK: Decoding

    private struct GeneratedPayload: Decodable {
        struct Item: Decodable {
            let name: String
            let blurb: String
            let ingredients: [String]
            let steps: [String]
            let cookingTime: Int
        }
        let recipes: [Item]
    }

    private struct StepsPayload: Decodable {
        let steps: [String]
    }

    /// A model answers in one language. Both slots hold that answer, so
    /// generated and bundled recipes are interchangeable everywhere else.
    static func decodeGenerated(_ raw: String) throws -> [Recipe] {
        let cleaned = AIClient.stripFences(raw)
        guard let data = cleaned.data(using: .utf8),
              let payload = try? JSONDecoder().decode(GeneratedPayload.self, from: data) else {
            throw RecipeError.invalidResponse
        }
        return payload.recipes.map { item in
            Recipe(
                name: LocalizedText(sv: item.name, en: item.name),
                blurb: LocalizedText(sv: item.blurb, en: item.blurb),
                ingredients: item.ingredients.map { RecipeIngredient(sv: $0, en: $0) },
                steps: LocalizedSteps(sv: item.steps, en: item.steps),
                cookingTime: item.cookingTime,
                difficulty: .easy,
                isGenerated: true
            )
        }
    }

    static func decodeSteps(_ raw: String) throws -> [String] {
        let cleaned = AIClient.stripFences(raw)
        guard let data = cleaned.data(using: .utf8),
              let payload = try? JSONDecoder().decode(StepsPayload.self, from: data) else {
            throw RecipeError.invalidResponse
        }
        return payload.steps
    }

    private static func recipe(from output: GeneratedRecipeOutput) -> Recipe {
        Recipe(
            name: LocalizedText(sv: output.name, en: output.name),
            blurb: LocalizedText(sv: output.blurb, en: output.blurb),
            ingredients: output.ingredients.map { RecipeIngredient(sv: $0, en: $0) },
            steps: LocalizedSteps(sv: output.steps, en: output.steps),
            cookingTime: output.cookingTime,
            difficulty: .easy,
            isGenerated: true
        )
    }
}
