import SwiftUI
import SwiftData
struct ShoppingListView: View {
    @Query private var items: [ShoppingListItem]
    var body: some View { Text("Shopping List").navigationTitle(S.shoppingList) }
}
