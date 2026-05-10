import SwiftUI
import SwiftData
struct RecipesView: View {
    @Query private var items: [PantryItem]
    var body: some View { Text("Recipes").navigationTitle(S.recipesTab) }
}
