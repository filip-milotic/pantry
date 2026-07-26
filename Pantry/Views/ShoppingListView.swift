import SwiftUI
import SwiftData

struct ShoppingListView: View {
    @Query(sort: \ShoppingListItem.addedDate) private var items: [ShoppingListItem]
    @Environment(\.modelContext) private var context

    @State private var showAddSheet       = false
    @State private var itemToEdit: ShoppingListItem? = nil
    @State private var showClearConfirm   = false

    private var unchecked: [ShoppingListItem] { items.filter { !$0.isChecked } }
    private var checked:   [ShoppingListItem] { items.filter {  $0.isChecked } }

    var body: some View {
        Group {
            if items.isEmpty {
                emptyState
            } else {
                List {
                    Section {
                        ForEach(unchecked) { item in
                            ShoppingRow(item: item, onEdit: { itemToEdit = item })
                                .swipeActions(edge: .trailing) {
                                    Button(role: .destructive) { delete(item) } label: {
                                        Label(S.delete, systemImage: "trash")
                                    }
                                }
                        }
                    }

                    if !checked.isEmpty {
                        Section(S.checkedSection) {
                            ForEach(checked) { item in
                                ShoppingRow(item: item, onEdit: { itemToEdit = item })
                                    .swipeActions(edge: .trailing) {
                                        Button(role: .destructive) { delete(item) } label: {
                                            Label(S.delete, systemImage: "trash")
                                        }
                                    }
                            }
                            Button(S.clearChecked) { deleteChecked() }
                                .foregroundStyle(Color.pantryExpired)
                        }
                    }
                }
            }
        }
        .navigationTitle(S.shoppingList)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { showAddSheet = true } label: { Image(systemName: "plus") }
            }
            if !items.isEmpty {
                ToolbarItem(placement: .secondaryAction) {
                    Button(S.clearAll, role: .destructive) { showClearConfirm = true }
                }
            }
        }
        .sheet(isPresented: $showAddSheet) {
            ShoppingItemEditorSheet(item: nil) { name, qty in
                let new = ShoppingListItem(name: name, quantity: qty)
                context.insert(new)
                try? context.save()
            }
        }
        .sheet(item: $itemToEdit) { item in
            ShoppingItemEditorSheet(item: item) { name, qty in
                item.name     = name
                item.quantity = qty
                try? context.save()
            }
        }
        .confirmationDialog(S.clearListTitle, isPresented: $showClearConfirm, titleVisibility: .visible) {
            Button(S.clear, role: .destructive) { deleteAll() }
            Button(S.cancel, role: .cancel) {}
        } message: {
            Text(S.clearListMessage)
        }
    }

    private func delete(_ item: ShoppingListItem) {
        context.delete(item)
        try? context.save()
    }

    private func deleteChecked() {
        checked.forEach { context.delete($0) }
        try? context.save()
    }

    private func deleteAll() {
        items.forEach { context.delete($0) }
        try? context.save()
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "cart")
                .font(.system(size: 48))
                .foregroundStyle(.tertiary)
            Text(S.emptyListTitle).font(.headline)
            Text(S.emptyListSub)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button(S.addShoppingItem) { showAddSheet = true }
                .buttonStyle(.borderedProminent)
                .tint(.pantryAccent)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - ShoppingRow

struct ShoppingRow: View {
    @Bindable var item: ShoppingListItem
    var onEdit: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button {
                item.isChecked.toggle()
            } label: {
                Image(systemName: item.isChecked ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(item.isChecked ? Color.pantryFresh : Color.secondary)
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 2) {
                Text(item.name)
                    .strikethrough(item.isChecked)
                    .foregroundStyle(item.isChecked ? .secondary : .primary)
                if item.quantity > 1 {
                    Text(String(format: S.quantityValue, item.quantity))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            Button { onEdit() } label: {
                Image(systemName: "pencil")
                    .foregroundStyle(.tertiary)
            }
            .buttonStyle(.plain)
        }
        .contentShape(Rectangle())
    }
}

// MARK: - ShoppingItemEditorSheet

struct ShoppingItemEditorSheet: View {
    let item: ShoppingListItem?
    var onSave: (String, Int) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var name     = ""
    @State private var quantity = 1

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(S.shoppingItemPlaceholder, text: $name)
                }
                Section {
                    Stepper(String(format: S.quantityValue, quantity), value: $quantity, in: 1...99)
                }
            }
            .navigationTitle(item == nil ? S.addShoppingItem : S.editShoppingItem)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(S.cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(S.save) {
                        onSave(name, quantity)
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .onAppear {
            name     = item?.name     ?? ""
            quantity = item?.quantity ?? 1
        }
    }
}
