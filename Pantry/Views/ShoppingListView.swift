import SwiftUI
import SwiftData

struct ShoppingListView: View {
    @Environment(\.modelContext) private var context

    @Query(sort: \ShoppingList.sortIndex) private var lists: [ShoppingList]

    @State private var selectedListID: UUID?
    @State private var isAddingItem = false
    @State private var draftName = ""
    @State private var draftQuantity = 1
    @FocusState private var draftFocused: Bool

    @State private var showNewListPrompt = false
    @State private var newListName = ""
    @State private var listBeingRenamed: ShoppingList?
    @State private var renameText = ""

    // MARK: - Active list

    private var activeList: ShoppingList? {
        if let selectedListID, let match = lists.first(where: { $0.id == selectedListID }) {
            return match
        }
        return lists.first(where: { $0.isDefault }) ?? lists.first
    }

    var body: some View {
        ZStack {
            Color.pantryBgGroup.ignoresSafeArea()

            VStack(spacing: 0) {
                header
                content
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .task { ShoppingList.ensureDefaultList(in: context) }
        .alert(S.newListTitle, isPresented: $showNewListPrompt) {
            TextField(S.newListPlaceholder, text: $newListName)
            Button(S.save) { createList() }
            Button(S.cancel, role: .cancel) { newListName = "" }
        }
        .alert(S.renameListTitle, isPresented: Binding(
            get: { listBeingRenamed != nil },
            set: { if !$0 { listBeingRenamed = nil } }
        )) {
            TextField(S.newListPlaceholder, text: $renameText)
            Button(S.save) { commitRename() }
            Button(S.cancel, role: .cancel) { listBeingRenamed = nil }
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(spacing: 10) {
            HStack(spacing: 7) {
                Image(systemName: "cart.fill")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Color.pantryAccent)
                VStack(alignment: .leading, spacing: 1) {
                    Text(activeList?.name ?? S.shoppingList)
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(Color.pantryText)
                    if let list = activeList, list.totalCount > 0 {
                        Text(S.listProgress(list.checkedCount, list.totalCount))
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Color.pantryTextMuted)
                            .contentTransition(.numericText())
                    }
                }
                Spacer()
                if let list = activeList, list.checkedCount > 0 {
                    Button {
                        clearChecked(in: list)
                    } label: {
                        Image(systemName: "arrow.up.trash")
                            .font(.system(size: 17))
                            .foregroundStyle(Color.pantryAccent)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(S.clearChecked)
                }
            }

            if let list = activeList, list.totalCount > 0 {
                progressBar(done: list.checkedCount, total: list.totalCount)
            }

            chipRow
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.30), lineWidth: 1)
                }
                .shadow(color: Color.black.opacity(0.07), radius: 16, y: 4)
        }
        .padding(.horizontal, 12)
        .padding(.top, 8)
        .padding(.bottom, 4)
    }

    private func progressBar(done: Int, total: Int) -> some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.primary.opacity(0.08))
                Capsule()
                    .fill(Color.pantryAccent)
                    .frame(width: geo.size.width * fraction(done, total))
            }
        }
        .frame(height: 5)
        .animation(.spring(response: 0.4, dampingFraction: 0.85), value: done)
    }

    private func fraction(_ done: Int, _ total: Int) -> CGFloat {
        guard total > 0 else { return 0 }
        return CGFloat(done) / CGFloat(total)
    }

    // MARK: - Chip row

    private var chipRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(lists) { list in
                    chip(for: list)
                }

                Button {
                    newListName = ""
                    showNewListPrompt = true
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color.pantryTextMuted)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(.ultraThinMaterial))
                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.30), lineWidth: 1))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(S.newListTitle)
            }
            .padding(.vertical, 1)
        }
    }

    private func chip(for list: ShoppingList) -> some View {
        let isActive = list.id == activeList?.id
        return Button {
            UISelectionFeedbackGenerator().selectionChanged()
            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                selectedListID = list.id
            }
        } label: {
            Text(list.name)
                .font(.system(size: 12, weight: isActive ? .semibold : .medium))
                .foregroundStyle(isActive ? Color.pantryOnAccent : Color.pantryText)
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background {
                    if isActive {
                        Capsule().fill(Color.pantryAccent)
                    } else {
                        Capsule().fill(.ultraThinMaterial)
                            .overlay(Capsule().strokeBorder(Color.white.opacity(0.30), lineWidth: 1))
                    }
                }
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button {
                listBeingRenamed = list
                renameText = list.name
            } label: {
                Label(S.renameListTitle, systemImage: "pencil")
            }
            if !list.isDefault {
                Button {
                    makeDefault(list)
                } label: {
                    Label(S.setAsDefaultList, systemImage: "star")
                }
            }
            // The last list can never be deleted — the swipe toast always needs
            // somewhere to add to.
            if lists.count > 1 {
                Button(role: .destructive) {
                    delete(list)
                } label: {
                    Label(S.deleteList, systemImage: "trash")
                }
            }
        }
    }

    // MARK: - Content

    @ViewBuilder
    private var content: some View {
        if let list = activeList {
            let groups = groupedActiveItems(in: list)
            List {
                ForEach(groups, id: \.key) { group in
                    Section {
                        ForEach(group.items) { item in
                            row(item)
                        }
                    } header: {
                        // Only earn a header when there is more than one group.
                        if groups.count > 1 {
                            Text(group.key.isEmpty ? S.uncategorised : group.key)
                                .font(.system(size: 11, weight: .semibold))
                                .tracking(0.5)
                                .foregroundStyle(Color.pantryTextMuted)
                        }
                    }
                }

                if !list.checkedItems.isEmpty {
                    Section {
                        ForEach(list.checkedItems) { item in
                            row(item)
                        }
                    } header: {
                        Text(S.checkedCount(list.checkedCount))
                            .font(.system(size: 11, weight: .semibold))
                            .tracking(0.5)
                            .foregroundStyle(Color.pantryTextMuted)
                            .textCase(nil)
                    }
                }

                Section { addItemRow }

                if list.totalCount == 0 && !isAddingItem {
                    Section { emptyHint }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
        } else {
            Spacer()
        }
    }

    private var emptyHint: some View {
        VStack(spacing: 6) {
            Text(S.shoppingListsEmpty)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Color.pantryText)
            Text(S.shoppingListsEmptySub)
                .font(.system(size: 13))
                .foregroundStyle(Color.pantryTextMuted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .listRowBackground(Color.clear)
    }

    // MARK: - Rows

    private func row(_ item: ShoppingListItem) -> some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            withAnimation(.spring(response: 0.32, dampingFraction: 0.8)) {
                item.isChecked.toggle()
                try? context.save()
            }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: item.isChecked ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 20))
                    .foregroundStyle(item.isChecked ? Color.pantryAccent : Color.pantryTextMuted)
                    .contentTransition(.symbolEffect(.replace))

                Text(item.name)
                    .font(.system(size: 15, weight: .medium))
                    .strikethrough(item.isChecked)
                    .foregroundStyle(item.isChecked ? Color.pantryTextMuted : Color.pantryText)

                Spacer(minLength: 0)

                if item.quantity > 1 {
                    Text("\(item.quantity)")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color.pantryTextMuted)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Color.primary.opacity(0.07)))
                }
            }
        }
        .buttonStyle(.plain)
        .opacity(item.isChecked ? 0.55 : 1)
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(role: .destructive) {
                withAnimation {
                    context.delete(item)
                    try? context.save()
                }
            } label: {
                Label(S.delete, systemImage: "trash")
            }
        }
    }

    @ViewBuilder
    private var addItemRow: some View {
        if isAddingItem {
            HStack(spacing: 12) {
                Image(systemName: "circle")
                    .font(.system(size: 20))
                    .foregroundStyle(Color.pantryTextMuted)

                TextField(S.shoppingItemPlaceholder, text: $draftName)
                    .font(.system(size: 15, weight: .medium))
                    .focused($draftFocused)
                    .submitLabel(.done)
                    .onSubmit { commitDraft() }

                Stepper("", value: $draftQuantity, in: 1...99)
                    .labelsHidden()
            }
        } else {
            Button {
                draftName = ""
                draftQuantity = 1
                isAddingItem = true
                draftFocused = true
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "plus")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(Color.pantryAccent)
                    Text(S.addItemRow)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Color.pantryAccent)
                    Spacer(minLength: 0)
                }
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Grouping

    private struct ItemGroup {
        let key: String
        let items: [ShoppingListItem]
    }

    private func groupedActiveItems(in list: ShoppingList) -> [ItemGroup] {
        let active = list.activeItems
        let keys = Set(active.map(\.category))
        // One category (or none) reads better flat than under a lone header.
        guard keys.count > 1 else {
            return active.isEmpty ? [] : [ItemGroup(key: "", items: active)]
        }
        return keys.sorted { lhs, rhs in
            if lhs.isEmpty { return false }
            if rhs.isEmpty { return true }
            return lhs.localizedCaseInsensitiveCompare(rhs) == .orderedAscending
        }
        .map { key in
            ItemGroup(key: key, items: active.filter { $0.category == key })
        }
    }

    // MARK: - Mutations

    private func commitDraft() {
        let trimmed = draftName.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, let list = activeList else {
            isAddingItem = false
            return
        }
        let item = ShoppingListItem(name: trimmed, quantity: draftQuantity, list: list)
        context.insert(item)
        try? context.save()

        // Stay in place so several items can be entered in a row.
        draftName = ""
        draftQuantity = 1
        draftFocused = true
    }

    private func createList() {
        let trimmed = newListName.trimmingCharacters(in: .whitespaces)
        newListName = ""
        guard !trimmed.isEmpty else { return }
        let next = (lists.map(\.sortIndex).max() ?? -1) + 1
        let list = ShoppingList(name: trimmed, sortIndex: next, isDefault: lists.isEmpty)
        context.insert(list)
        try? context.save()
        selectedListID = list.id
    }

    private func commitRename() {
        guard let list = listBeingRenamed else { return }
        let trimmed = renameText.trimmingCharacters(in: .whitespaces)
        if !trimmed.isEmpty {
            list.name = trimmed
            try? context.save()
        }
        listBeingRenamed = nil
    }

    private func makeDefault(_ list: ShoppingList) {
        for other in lists { other.isDefault = false }
        list.isDefault = true
        try? context.save()
    }

    private func delete(_ list: ShoppingList) {
        let wasDefault = list.isDefault
        let survivors = lists.filter { $0.id != list.id }.sorted { $0.sortIndex < $1.sortIndex }
        context.delete(list)
        // Deleting the default promotes the lowest remaining sortIndex, in the
        // same save, so a default always exists.
        if wasDefault, let heir = survivors.first { heir.isDefault = true }
        try? context.save()
        selectedListID = survivors.first?.id
    }

    private func clearChecked(in list: ShoppingList) {
        withAnimation {
            for item in list.checkedItems { context.delete(item) }
            try? context.save()
        }
    }
}
