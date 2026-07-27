import SwiftUI
struct RecipeCardView: View {
    let recipe: Recipe
    var body: some View { Text(recipe.name.resolved) }
}
