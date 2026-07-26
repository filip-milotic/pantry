import Foundation
import SwiftData

@Model
final class ShoppingList {
    var id: UUID = UUID()
    var name: String = ""
    var sortIndex: Int = 0
    var isDefault: Bool = false
    var createdDate: Date = Date()

    /// Optional on both sides — CloudKit requires optional relationships.
    @Relationship(deleteRule: .cascade, inverse: \ShoppingListItem.list)
    var items: [ShoppingListItem]?

    init(name: String, sortIndex: Int = 0, isDefault: Bool = false) {
        self.id = UUID()
        self.name = name
        self.sortIndex = sortIndex
        self.isDefault = isDefault
        self.createdDate = Date()
        self.items = []
    }

    /// Items in a stable display order, unchecked first.
    var activeItems: [ShoppingListItem] {
        (items ?? []).filter { !$0.isChecked }.sorted { $0.addedDate < $1.addedDate }
    }

    var checkedItems: [ShoppingListItem] {
        (items ?? []).filter { $0.isChecked }.sorted { $0.addedDate < $1.addedDate }
    }

    var totalCount: Int { items?.count ?? 0 }
    var checkedCount: Int { checkedItems.count }
}

// MARK: - Bootstrap and orphan adoption

extension ShoppingList {

    /// Ensures a default list exists and that no item is left unreachable.
    ///
    /// Every `ShoppingListItem` created before schema V4 has `list == nil`, and a
    /// lightweight migration cannot assign relationships — so adoption happens
    /// here. Keyed on the absence of lists rather than a stored "did migrate"
    /// flag, which cannot drift out of sync with the actual store. Safe to call
    /// on every launch.
    @MainActor
    @discardableResult
    static func ensureDefaultList(in context: ModelContext) -> ShoppingList? {
        let lists = (try? context.fetch(FetchDescriptor<ShoppingList>())) ?? []

        let target: ShoppingList
        if let existing = lists.first(where: { $0.isDefault }) ?? lists.sorted(by: { $0.sortIndex < $1.sortIndex }).first {
            target = existing
            // Repair the case where no list is flagged default.
            if !lists.contains(where: { $0.isDefault }) { target.isDefault = true }
        } else {
            target = ShoppingList(name: S.shoppingListDefaultName, sortIndex: 0, isDefault: true)
            context.insert(target)
        }

        // Adopt anything orphaned, whether from the V4 upgrade or a deleted list.
        let orphans = (try? context.fetch(
            FetchDescriptor<ShoppingListItem>(predicate: #Predicate { $0.list == nil })
        )) ?? []
        for orphan in orphans { orphan.list = target }

        try? context.save()
        return target
    }

    /// The list a toast or quick-add should target.
    @MainActor
    static func defaultList(in context: ModelContext) -> ShoppingList? {
        let lists = (try? context.fetch(FetchDescriptor<ShoppingList>())) ?? []
        if let flagged = lists.first(where: { $0.isDefault }) { return flagged }
        return ensureDefaultList(in: context)
    }
}
