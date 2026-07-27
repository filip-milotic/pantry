import SwiftData
import SwiftUI

struct RecipeDetailView: View {
    let recipe: Recipe
    let store: RecipeStore

    @Environment(\.modelContext) private var modelContext
    @Query private var items: [PantryItem]
    @Query private var savedRecipes: [SavedRecipe]

    @State private var steps: [String] = []
    @State private var stepsFailed = false
    @State private var isLoadingSteps = false
    @State private var toast: ToastContent?
    @State private var shareText: String?

    private var isSaved: Bool { savedRecipes.contains { $0.id == recipe.id } }

    /// Pantry items this recipe actually uses — the ones "cooked it" consumes.
    private var matchedItems: [PantryItem] {
        items.filter { item in
            let token = PantryToken(
                name: item.name,
                category: item.category,
                daysUntilExpiry: item.daysUntilExpiry
            )
            return recipe.ingredients.contains { RecipeMatcher.matches($0, token) }
        }
    }

    private var missingIngredients: [RecipeIngredient] {
        recipe.ingredients.filter { ingredient in
            !items.contains { item in
                RecipeMatcher.matches(ingredient, PantryToken(
                    name: item.name,
                    category: item.category,
                    daysUntilExpiry: item.daysUntilExpiry
                ))
            }
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                title
                ingredientsSection
                stepsSection
                actions
            }
            .padding(20)
            .padding(.bottom, 120)
        }
        .background(Color.pantryBg.ignoresSafeArea())
        .navigationTitle(recipe.name.resolved)
        .navigationBarTitleDisplayMode(.inline)
        .pantryToast($toast)
        .sheet(item: Binding(
            get: { shareText.map { SharePayload(text: $0) } },
            set: { shareText = $0?.text }
        )) { payload in
            ShareSheet(text: payload.text)
        }
        .task { await loadSteps() }
    }

    // MARK: Sections

    private var title: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(recipe.name.resolved)
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(Color.pantryText)

            HStack(spacing: 10) {
                Text(S.recipeMinutes(recipe.cookingTime))
                Text("·")
                Text(recipe.difficulty.label)
            }
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(Color.pantryTextMuted)

            if !recipe.blurb.resolved.isEmpty {
                Text(recipe.blurb.resolved)
                    .font(.system(size: 15))
                    .foregroundStyle(Color.pantryTextMuted)
                    .padding(.top, 4)
            }
        }
    }

    private var ingredientsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(S.recipeIngredients)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Color.pantryTextDim)
                .tracking(0.6)

            FlowRow(spacing: 6) {
                ForEach(recipe.ingredients) { ingredient in
                    let available = !missingIngredients.contains(ingredient)
                    Text(ingredient.display)
                        .font(.system(size: 13, weight: .medium))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(available ? Color.pantryFreshBg : Color.pantrySurfaceAlt, in: Capsule())
                        .foregroundStyle(available ? Color.pantryFresh : Color.pantryTextDim)
                        .accessibilityLabel("\(ingredient.display), \(available ? S.ingredientAvailable : S.ingredientMissing)")
                }
            }
        }
    }

    private var stepsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(S.recipeSteps)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Color.pantryTextDim)
                .tracking(0.6)

            if isLoadingSteps {
                ForEach(0..<3, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: 6)
                        .fill(Color.pantrySurfaceAlt)
                        .frame(height: 16)
                        .frame(maxWidth: .infinity)
                }
            } else if stepsFailed {
                HStack(spacing: 12) {
                    Text(S.recipeStepsFailed)
                        .font(.system(size: 14))
                        .foregroundStyle(Color.pantryTextMuted)
                    Button(S.recipeRetry) { Task { await loadSteps() } }
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Color.pantryAccent)
                }
            } else {
                ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                    HStack(alignment: .top, spacing: 10) {
                        Text("\(index + 1)")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(Color.pantryAccent)
                            .frame(width: 22, height: 22)
                            .background(Color.pantryAccentBg, in: Circle())

                        Text(step)
                            .font(.system(size: 15))
                            .foregroundStyle(Color.pantryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    private var actions: some View {
        VStack(spacing: 10) {
            Button { cookIt() } label: {
                actionLabel(S.recipeCookedIt, icon: "checkmark.circle.fill", prominent: true)
            }
            .buttonStyle(.plain)
            .disabled(matchedItems.isEmpty)
            .opacity(matchedItems.isEmpty ? 0.5 : 1)

            if !missingIngredients.isEmpty {
                Button { addMissingToList() } label: {
                    actionLabel(S.addMissingToListTitle, icon: "cart.badge.plus", prominent: false)
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 10) {
                Button { toggleSave() } label: {
                    actionLabel(isSaved ? S.recipeSaved : S.recipeSave,
                                icon: isSaved ? "bookmark.fill" : "bookmark",
                                prominent: false)
                }
                .buttonStyle(.plain)

                Button { shareText = shareBody } label: {
                    actionLabel(S.recipeShare, icon: "square.and.arrow.up", prominent: false)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func actionLabel(_ title: String, icon: String, prominent: Bool) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
            Text(title)
        }
        .font(.system(size: 15, weight: .semibold))
        .frame(maxWidth: .infinity)
        .frame(height: 50)
        .background(
            prominent ? Color.pantryAccent : Color.pantrySurface,
            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
        )
        .foregroundStyle(prominent ? Color.pantryOnAccent : Color.pantryAccent)
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(prominent ? .clear : Color.pantrySep, lineWidth: 1)
        )
    }

    // MARK: Behaviour

    private func loadSteps() async {
        guard steps.isEmpty else { return }
        isLoadingSteps = true
        stepsFailed = false
        defer { isLoadingSteps = false }

        do {
            steps = try await store.steps(for: recipe)
            backfillSavedSteps()
        } catch {
            stepsFailed = true
        }
    }

    /// A recipe saved straight from the list has no method yet. Once it loads,
    /// write it into the saved copy so it is there offline next time.
    private func backfillSavedSteps() {
        guard !steps.isEmpty,
              let saved = savedRecipes.first(where: { $0.id == recipe.id }),
              (S.isSv ? saved.stepsSv : saved.stepsEn).isEmpty else { return }

        saved.updateSteps(steps, isSwedish: S.isSv)
        try? modelContext.save()
    }

    /// Logs and removes every pantry item the recipe used. Household sync can
    /// delete an item underneath us, so the count reported is the count that
    /// actually went through.
    private func cookIt() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()

        var consumed = 0
        for item in matchedItems {
            guard item.modelContext != nil else { continue }
            modelContext.insert(ConsumptionLog(
                productName: item.name,
                category: item.category.isEmpty ? "Other" : item.category,
                addedDate: item.addedDate,
                loggedDate: .now,
                actualDuration: item.daysSincePurchase,
                outcome: .consumed
            ))
            modelContext.delete(item)
            consumed += 1
        }
        try? modelContext.save()

        toast = ToastContent(message: S.recipeConsumed(consumed))
    }

    private func addMissingToList() {
        guard let list = ShoppingList.defaultList(in: modelContext) else { return }
        for ingredient in missingIngredients {
            modelContext.insert(ShoppingListItem(name: ingredient.display, list: list))
        }
        try? modelContext.save()
        toast = ToastContent(message: S.recipeAddedToList(missingIngredients.count))
    }

    private func toggleSave() {
        if let existing = savedRecipes.first(where: { $0.id == recipe.id }) {
            modelContext.delete(existing)
        } else {
            var toSave = recipe
            // Persist whatever steps we have; a recipe saved before the method
            // loaded gets them filled in on first open.
            if !steps.isEmpty, recipe.steps.resolved.isEmpty {
                toSave = Recipe(
                    id: recipe.id,
                    name: recipe.name,
                    blurb: recipe.blurb,
                    ingredients: recipe.ingredients,
                    steps: LocalizedSteps(sv: steps, en: steps),
                    cookingTime: recipe.cookingTime,
                    difficulty: recipe.difficulty,
                    isGenerated: recipe.isGenerated
                )
            }
            modelContext.insert(SavedRecipe(recipe: toSave))
        }
        try? modelContext.save()
    }

    private var shareBody: String {
        var lines = [recipe.name.resolved, "", recipe.blurb.resolved, "", S.recipeIngredients]
        lines += recipe.ingredients.map { "· \($0.display)" }
        if !steps.isEmpty {
            lines += ["", S.recipeSteps]
            lines += steps.enumerated().map { "\($0.offset + 1). \($0.element)" }
        }
        return lines.joined(separator: "\n")
    }
}

// MARK: - Share

private struct SharePayload: Identifiable {
    let text: String
    var id: String { text }
}

private struct ShareSheet: UIViewControllerRepresentable {
    let text: String

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [text], applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
