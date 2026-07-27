import Foundation
import FoundationModels

// MARK: - Structured output

/// The shape the on-device model is asked to fill in. Guided generation keeps
/// the model from free-forming prose we'd then have to parse.
@Generable
struct ReceiptItemsOutput {
    @Guide(description: "Every grocery product on the receipt, in the order printed.")
    var items: [ReceiptLineOutput]
}

@Generable
struct ReceiptLineOutput {
    @Guide(description: "The product name, cleaned up and human readable. Swedish receipts often abbreviate — expand to the full everyday word.")
    var name: String

    @Guide(description: "One food category, lowercase, such as dairy, meat, produce, bakery, frozen, pantry, drinks, other.")
    var category: String
}

// MARK: - On-device inference

/// Thin wrapper over Apple's on-device model. Everything here is best-effort:
/// callers fall back to another tier when `isAvailable` is false or a call throws.
struct FoundationModelsInference {

    static var isAvailable: Bool {
        if case .available = SystemLanguageModel.default.availability { return true }
        return false
    }

    static let instructions = """
    You read Swedish and English grocery receipts. Given the raw OCR text of a \
    receipt, list only the actual food and household products that were bought.

    Ignore everything that is not a purchased product: store names, addresses, \
    organisation numbers, dates, times, cashier and receipt numbers, totals, \
    subtotals, VAT ("moms"), rounding ("öresavrundning"), payment lines \
    ("kort", "kontant", "betalt"), loyalty and bonus lines, discounts, and any \
    marketing text.

    Expand abbreviations into everyday words. Do not invent products that are \
    not in the text.
    """

    func extractItems(fromReceiptText text: String) async throws -> [ExtractedReceiptItem] {
        let session = LanguageModelSession(instructions: Self.instructions)
        let response = try await session.respond(
            to: "Receipt text:\n\n\(text)",
            generating: ReceiptItemsOutput.self
        )
        return response.content.items.map {
            ExtractedReceiptItem(name: $0.name, category: $0.category)
        }
    }

    /// Kept for callers that want raw text rather than guided output.
    func generate(prompt: String) async throws -> String {
        let session = LanguageModelSession()
        return try await session.respond(to: prompt).content
    }

    // MARK: - Recipes

    static let recipeInstructions = """
    You suggest home cooking based on what someone already has. Given a list of \
    ingredients in their fridge, propose realistic everyday dishes that use as \
    many of them as possible, prioritising the ones marked as expiring soonest.

    Prefer simple dishes with few extra ingredients. Do not invent exotic \
    components. Never suggest anything unsafe to eat.
    """

    func generateRecipes(
        fromIngredients ingredients: [String],
        prompt: String?,
        language: String
    ) async throws -> GeneratedRecipesOutput {
        let session = LanguageModelSession(instructions: Self.recipeInstructions)
        var request = "Answer in \(language).\n\nIngredients available:\n\(ingredients.joined(separator: ", "))"
        if let prompt, !prompt.isEmpty {
            request += "\n\nThe cook also asked for: \(prompt)"
        }
        return try await session.respond(to: request, generating: GeneratedRecipesOutput.self).content
    }

    func generateSteps(
        forRecipeNamed name: String,
        ingredients: [String],
        language: String
    ) async throws -> [String] {
        let session = LanguageModelSession(instructions: Self.recipeInstructions)
        let request = """
        Answer in \(language).

        Write the cooking steps for "\(name)", using: \(ingredients.joined(separator: ", ")).
        """
        return try await session.respond(to: request, generating: GeneratedStepsOutput.self).content.steps
    }
}

// MARK: - Recipe generation output

@Generable
struct GeneratedRecipesOutput {
    @Guide(description: "Between two and four recipes that use the listed ingredients.")
    var recipes: [GeneratedRecipeOutput]
}

@Generable
struct GeneratedRecipeOutput {
    @Guide(description: "The dish name, in the requested language.")
    var name: String

    @Guide(description: "Two sentences describing the dish, in the requested language.")
    var blurb: String

    @Guide(description: "Every ingredient needed, as everyday singular words in the requested language.")
    var ingredients: [String]

    @Guide(description: "Numbered cooking steps, one sentence each, in the requested language.")
    var steps: [String]

    @Guide(description: "Total cooking time in minutes.")
    var cookingTime: Int
}

@Generable
struct GeneratedStepsOutput {
    @Guide(description: "Numbered cooking steps, one sentence each, in the requested language.")
    var steps: [String]
}
