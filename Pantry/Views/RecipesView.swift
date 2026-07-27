import SwiftData
import SwiftUI

struct RecipesView: View {
    @Query(
        filter: #Predicate<PantryItem> { $0.needsDateTriage == false },
        sort: \PantryItem.expiryDate,
        order: .forward
    ) private var items: [PantryItem]

    @State private var store = RecipeStore()
    @State private var query = ""
    @State private var showSaved = false
    @State private var selected: Recipe?
    @FocusState private var askFocused: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isRevealed = false

    /// The ask field only prompts on a tier that can; otherwise it searches.
    private var canPrompt: Bool { AITier.current != .localDB }

    private var expiringCount: Int {
        items.filter { $0.daysUntilExpiry <= 7 && !$0.expiryDateUnknown }.count
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 20) {
                header
                askField

                if let error = store.error {
                    errorNotice(error)
                }

                if store.catalogFailed {
                    emptyState(title: S.recipeFileMissing, subtitle: "")
                } else if items.isEmpty {
                    emptyState(title: S.recipesEmptyAllTitle, subtitle: S.recipesEmptyAllSub)
                } else if let results = store.promptResults {
                    band(S.recipeBandPrompt, results)
                } else {
                    let rescueBand = store.generated + filtered(store.rescue)
                    if !rescueBand.isEmpty {
                        band(S.recipeBandRescue, rescueBand)
                    }

                    let pantryBand = filtered(store.pantry)
                    if !pantryBand.isEmpty {
                        band(S.recipeBandPantry, pantryBand)
                    }

                    generateButton
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 120)
            .opacity(isRevealed ? 1 : 0)
            .offset(y: isRevealed ? 0 : 12)
        }
        .background(Color.pantryBg.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: $selected) { recipe in
            RecipeDetailView(recipe: recipe, store: store)
        }
        .sheet(isPresented: $showSaved) {
            SavedRecipesSheet(store: store)
        }
        .task {
            store.refresh(items: items)
            withAnimation(reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.85)) {
                isRevealed = true
            }
            await store.generateIfStale()
        }
        .onChange(of: items.count) { _, _ in
            store.refresh(items: items)
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(S.recipesTab)
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(Color.pantryText)
                Text(S.expiringItemCount(expiringCount))
                    .font(.system(size: 13))
                    .foregroundStyle(Color.pantryTextMuted)
            }

            Spacer()

            Button { showSaved = true } label: {
                Image(systemName: "bookmark")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Color.pantryAccent)
                    .frame(width: 40, height: 40)
                    .background(Color.pantryAccentBg, in: Circle())
            }
            .accessibilityLabel(S.recipeSavedTitle)
        }
        .padding(.top, 8)
    }

    // MARK: Ask

    private var askField: some View {
        HStack(spacing: 10) {
            Image(systemName: canPrompt ? "sparkles" : "magnifyingglass")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Color.pantryTextDim)

            TextField(canPrompt ? S.recipeAskPlaceholder : S.recipeSearchPlaceholder, text: $query)
                .focused($askFocused)
                .submitLabel(canPrompt ? .go : .search)
                .foregroundStyle(Color.pantryText)
                .onSubmit {
                    guard canPrompt, !query.isEmpty else { return }
                    Task { await store.generate(prompt: query) }
                }

            if !query.isEmpty {
                Button {
                    query = ""
                    store.clearPromptResults()
                    askFocused = false
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Color.pantryTextDim)
                }
                .accessibilityLabel(S.recipeDismiss)
            }

            if store.isGenerating {
                ProgressView().controlSize(.small)
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 46)
        .background(Color.pantrySurface, in: Capsule())
        .overlay(Capsule().stroke(Color.pantrySep, lineWidth: 1))
    }

    /// On a prompting tier the field's text is a request, not a filter, so it
    /// must not also narrow the bands.
    private func filtered(_ suggestions: [RecipeSuggestion]) -> [RecipeSuggestion] {
        guard !canPrompt, !query.isEmpty else { return suggestions }
        return suggestions.filter {
            $0.recipe.name.resolved.localizedCaseInsensitiveContains(query) ||
            $0.recipe.ingredients.contains { $0.display.localizedCaseInsensitiveContains(query) }
        }
    }

    // MARK: Bands

    private func band(_ title: String, _ suggestions: [RecipeSuggestion]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Color.pantryTextDim)
                .tracking(0.6)

            ForEach(suggestions) { suggestion in
                Button { selected = suggestion.recipe } label: {
                    RecipeCardView(suggestion: suggestion)
                }
                .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder
    private var generateButton: some View {
        if AITier.current != .localDB {
            Button {
                Task { await store.generate() }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "sparkles")
                    Text(store.isGenerating ? S.generatingSuggestions : S.regenerateSuggestions)
                }
                .font(.system(size: 15, weight: .semibold))
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(Color.pantryAccentBg, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .foregroundStyle(Color.pantryAccent)
            }
            .buttonStyle(.plain)
            .disabled(store.isGenerating)
        }
    }

    // MARK: Notices

    private func errorNotice(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(Color.pantrySoon)

            Text(message)
                .font(.system(size: 13))
                .foregroundStyle(Color.pantryText)

            Spacer(minLength: 0)

            Button(S.recipeDismiss) { store.dismissError() }
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Color.pantryAccent)
        }
        .padding(12)
        .background(Color.pantrySoonBg, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func emptyState(title: String, subtitle: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: "fork.knife")
                .font(.system(size: 32))
                .foregroundStyle(Color.pantryTextDim)
            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Color.pantryText)
            if !subtitle.isEmpty {
                Text(subtitle)
                    .font(.system(size: 14))
                    .foregroundStyle(Color.pantryTextMuted)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 60)
    }
}
