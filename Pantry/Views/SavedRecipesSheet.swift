import SwiftData
import SwiftUI

struct SavedRecipesSheet: View {
    let store: RecipeStore

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \SavedRecipe.savedDate, order: .reverse) private var saved: [SavedRecipe]

    var body: some View {
        NavigationStack {
            Group {
                if saved.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "bookmark")
                            .font(.system(size: 32))
                            .foregroundStyle(Color.pantryTextDim)
                        Text(S.recipeSavedEmpty)
                            .font(.system(size: 15))
                            .foregroundStyle(Color.pantryTextMuted)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            ForEach(saved) { item in
                                NavigationLink {
                                    RecipeDetailView(recipe: item.recipe, store: store)
                                } label: {
                                    RecipeCardView(suggestion: RecipeSuggestion(
                                        recipe: item.recipe,
                                        matched: [],
                                        missing: [],
                                        rescuedItems: [],
                                        rescueScore: 0,
                                        coverage: 0
                                    ))
                                }
                                .buttonStyle(.plain)
                                .contextMenu {
                                    Button(role: .destructive) {
                                        modelContext.delete(item)
                                        try? modelContext.save()
                                    } label: {
                                        Label(S.delete, systemImage: "trash")
                                    }
                                }
                            }
                        }
                        .padding(20)
                    }
                }
            }
            .background(Color.pantryBg.ignoresSafeArea())
            .navigationTitle(S.recipeSavedTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(S.done) { dismiss() }
                        .foregroundStyle(Color.pantryAccent)
                }
            }
        }
    }
}
