import Foundation
import SwiftData

@Model
final class ShoppingListItem {
    var id: UUID
    var name: String
    var quantity: Int
    var isChecked: Bool
    var addedDate: Date

    init(name: String, quantity: Int = 1) {
        self.id = UUID()
        self.name = name
        self.quantity = quantity
        self.isChecked = false
        self.addedDate = Date()
    }
}
