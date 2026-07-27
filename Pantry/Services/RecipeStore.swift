import Foundation
import Observation
import SwiftData

/// Orchestrates the Recipes page: local matching first and synchronously, then
/// AI enrichment when the tier allows and the pantry has actually changed.
@MainActor
@Observable
final class RecipeStore {

    // MARK: State

    private(set) var rescue: [RecipeSuggestion] = []
    private(set) var pantry: [RecipeSuggestion] = []
    /// Generated recipes, shown above the rescue band.
    private(set) var generated: [RecipeSuggestion] = []
    /// Results of a free prompt; when non-nil these replace both bands.
    private(set) var promptResults: [RecipeSuggestion]?

    private(set) var isGenerating = false
    private(set) var error: String?
    private(set) var catalogFailed = false

    private var tokens: [PantryToken] = []
    private var stepsCache: [UUID: [String]] = [:]

    private let generator = RecipeGenerator()

    private var autoGenerate: Bool {
        UserDefaults.standard.object(forKey: "recipeAutoGenerate") as? Bool ?? true
    }

    // MARK: Refresh

    /// Called on appear and whenever the pantry query changes. Local matching
    /// is synchronous so the page never paints empty.
    func refresh(items: [PantryItem]) {
        tokens = items
            .filter { !$0.expiryDateUnknown }
            .map { PantryToken(name: $0.name, category: $0.category, daysUntilExpiry: $0.daysUntilExpiry) }

        let recipes: [Recipe]
        do {
            recipes = try RecipeCatalog.load()
            catalogFailed = false
        } catch {
            catalogFailed = true
            rescue = []
            pantry = []
            return
        }

        let result = RecipeMatcher.suggestions(recipes: recipes, tokens: tokens)
        rescue = result.rescue
        pantry = result.pantry

        loadCachedGeneration()
    }

    /// Decides whether to spend a generation. Call after `refresh`.
    func generateIfStale() async {
        guard autoGenerate, AITier.current != .localDB, !tokens.isEmpty else { return }

        let fingerprint = PantryFingerprint.value(for: tokens)
        guard SuggestionCache.read()?.fingerprint != fingerprint else { return }

        await generate()
    }

    /// The explicit "Generera nya förslag" action.
    func generate(prompt: String? = nil) async {
        guard !isGenerating else { return }
        isGenerating = true
        error = nil
        defer { isGenerating = false }

        do {
            let recipes = try await generator.generateSuggestions(from: tokens, prompt: prompt)
            let suggestions = recipes.map { asSuggestion($0) }

            if let prompt, !prompt.isEmpty {
                promptResults = suggestions
            } else {
                generated = suggestions
                SuggestionCache.write(
                    fingerprint: PantryFingerprint.value(for: tokens),
                    recipes: recipes
                )
            }
        } catch {
            self.error = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }

    func clearPromptResults() {
        promptResults = nil
    }

    func dismissError() {
        error = nil
    }

    // MARK: Steps

    /// Bundled recipes answer instantly; generated ones hit the cache, then the
    /// model. Throws so the detail view can offer a retry.
    func steps(for recipe: Recipe) async throws -> [String] {
        if !recipe.steps.resolved.isEmpty { return recipe.steps.resolved }
        if let cached = stepsCache[recipe.id] { return cached }
        if let cached = SuggestionCache.read()?.steps[recipe.id.uuidString] {
            stepsCache[recipe.id] = cached
            return cached
        }

        let generated = try await generator.steps(for: recipe)
        stepsCache[recipe.id] = generated
        SuggestionCache.writeSteps(generated, for: recipe.id)
        return generated
    }

    // MARK: Helpers

    private func loadCachedGeneration() {
        guard let payload = SuggestionCache.read(),
              payload.fingerprint == PantryFingerprint.value(for: tokens) else {
            generated = []
            return
        }
        generated = payload.recipes.map { asSuggestion($0) }
    }

    /// Generated recipes get run through the matcher against a single recipe so
    /// their chips show what you have and what you don't, exactly like a
    /// bundled one. If it fails a cutoff it is still shown — the model was
    /// asked for it, so hiding it would be baffling.
    private func asSuggestion(_ recipe: Recipe) -> RecipeSuggestion {
        let matched = RecipeMatcher.suggestions(recipes: [recipe], tokens: tokens)
        if let hit = (matched.rescue + matched.pantry).first { return hit }

        return RecipeSuggestion(
            recipe: recipe,
            matched: [],
            missing: recipe.ingredients,
            rescuedItems: [],
            rescueScore: 0,
            coverage: 0
        )
    }
}
