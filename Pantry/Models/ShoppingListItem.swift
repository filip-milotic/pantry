import Foundation
import SwiftData

@Model
final class ShoppingListItem {
    var id: UUID
    var name: String
    var quantity: Int
    var isChecked: Bool
    var addedDate: Date

    /// Grouping hint, inherited from the pantry item when added by a swipe.
    /// Empty means ungrouped.
    var category: String = ""

    /// Optional because CloudKit requires optional relationships. Items created
    /// before schema V4 have nil here until `ShoppingList.ensureDefaultList`
    /// adopts them.
    var list: ShoppingList?

    init(name: String, quantity: Int = 1, category: String = "", list: ShoppingList? = nil) {
        self.id = UUID()
        self.name = name
        self.quantity = quantity
        self.isChecked = false
        self.addedDate = Date()
        self.category = category
        self.list = list
    }
}
