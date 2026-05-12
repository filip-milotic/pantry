import SwiftUI
import SwiftData

enum ItemFilter: String, CaseIterable {
    case all, urgent, fresh
    var label: String {
        switch self {
        case .all:    return S.total
        case .urgent: return S.urgent
        case .fresh:  return S.fresh
        }
    }
}

enum ItemSort: String, CaseIterable {
    case daysLeft, name, category
    var label: String {
        switch self {
        case .daysLeft:  return S.daysLeft
        case .name:      return S.nameSort
        case .category:  return S.category
        }
    }
    var icon: String {
        switch self {
        case .daysLeft:  return "clock"
        case .name:      return "textformat.abc"
        case .category:  return "tag"
        }
    }
}

struct HomeView: View {
    @Binding var showAddFlow: Bool
    @Query private var allItems: [PantryItem]
    @Environment(\.modelContext) private var context

    @State private var searchText    = ""
    @State private var activeFilter: ItemFilter = .all
    @State private var activeSort:   ItemSort   = .daysLeft
    @State private var showSettings     = false
    @State private var showStats        = false
    @State private var editingItem: PantryItem? = nil
    @State private var categoryService  = CategoryService()

    private var searchFiltered: [PantryItem] {
        let base = allItems.filter { !$0.name.isEmpty }
        guard !searchText.isEmpty else { return base }
        return base.filter {
            $0.name.localizedCaseInsensitiveContains(searchText) ||
            $0.brand.localizedCaseInsensitiveContains(searchText)
        }
    }

    private var urgentCount: Int { searchFiltered.filter { $0.daysUntilExpiry <= 3 }.count }
    private var freshCount:  Int { searchFiltered.filter { $0.daysUntilExpiry  > 3 }.count }

    private var filtered: [PantryItem] {
        let base: [PantryItem]
        switch activeFilter {
        case .all:    base = searchFiltered
        case .urgent: base = searchFiltered.filter { $0.daysUntilExpiry <= 3 }
        case .fresh:  base = searchFiltered.filter { $0.daysUntilExpiry  > 3 }
        }
        switch activeSort {
        case .daysLeft:  return base.sorted { $0.expiryDate < $1.expiryDate }
        case .name:      return base.sorted { $0.name.localizedCompare($1.name) == .orderedAscending }
        case .category:  return base.sorted { $0.category.localizedCompare($1.category) == .orderedAscending }
        }
    }

    private var expiringWithin3Count: Int {
        allItems.filter { $0.daysUntilExpiry >= 0 && $0.daysUntilExpiry <= 3 }.count
    }

    var body: some View {
        ZStack(alignment: .top) {
            Color(.systemGroupedBackground).ignoresSafeArea()

            VStack(spacing: 0) {
                headerBar
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    .padding(.bottom, 10)

                searchBar
                    .padding(.horizontal, 16)
                    .padding(.bottom, 12)

                statTiles
                    .padding(.horizontal, 16)
                    .padding(.bottom, 10)

                if expiringWithin3Count > 0 && searchText.isEmpty && activeFilter == .all {
                    expiringBanner
                        .padding(.horizontal, 16)
                        .padding(.bottom, 10)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }

                listSectionHeader
                    .padding(.horizontal, 20)
                    .padding(.bottom, 4)

                if filtered.isEmpty {
                    emptyState
                        .transition(.opacity)
                } else {
                    List {
                        ForEach(filtered) { item in
                            ItemCardView(
                                item: item,
                                onDelete: { delete(item) },
                                onEdit:   { editingItem = item }
                            )
                            .transition(.asymmetric(
                                insertion: .move(edge: .top).combined(with: .opacity),
                                removal: .opacity
                            ))
                            .swipeActions(edge: .leading, allowsFullSwipe: true) {
                                Button { logAndDelete(item, outcome: .consumed) } label: {
                                    Label(S.ateIt, systemImage: "checkmark.circle.fill")
                                }
                                .tint(.pantryFresh)
                            }
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button(role: .destructive) { logAndDelete(item, outcome: .discarded) } label: {
                                    Label(S.hadToToss, systemImage: "trash")
                                }
                                .tint(.pantryExpired)
                            }
                            .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                        }
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                    .animation(.spring(response: 0.3, dampingFraction: 0.7), value: activeFilter)
                    .animation(.spring(response: 0.3, dampingFraction: 0.7), value: searchText)
                    .animation(.spring(response: 0.3, dampingFraction: 0.7), value: activeSort)
                }
            }
        }
        // Sheets
        .sheet(isPresented: $showSettings) {
            SettingsView()
        }
        .sheet(isPresented: $showStats) {
            NavigationStack { StatisticsView() }
        }
        .sheet(item: $editingItem) { item in
            AddItemView(
                itemType: item.isFrozen ? .frozen : (item.estimatedDuration != nil ? .freshProduce : .hasDate),
                initialBarcode: item.barcode,
                initialDate: item.expiryDate,
                onSave: { _ in }
            )
        }
    }

    // MARK: - Header bar

    private var headerBar: some View {
        HStack(alignment: .center) {
            HStack(spacing: 8) {
                Image(systemName: "basket.fill")
                    .font(.title3)
                    .foregroundStyle(Color.pantryAccent)
                Text("Pantry")
                    .font(.title3).bold()
            }
            Spacer()
            HStack(spacing: 4) {
                Menu {
                    ForEach(ItemSort.allCases, id: \.self) { sort in
                        Button {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                                activeSort = sort
                            }
                        } label: {
                            Label(sort.label, systemImage: activeSort == sort ? "checkmark" : sort.icon)
                        }
                    }
                } label: {
                    Image(systemName: "arrow.up.arrow.down")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(Color.primary)
                        .frame(width: 36, height: 36)
                        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 10))
                }
                headerButton("chart.bar.fill") { showStats = true }
                headerButton("gearshape.fill") { showSettings = true }
            }
        }
    }

    private func headerButton(_ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(Color.primary)
                .frame(width: 36, height: 36)
                .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 10))
        }
    }

    // MARK: - Search bar

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.tertiary)
            TextField(S.searchItems, text: $searchText)
                .font(.subheadline)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Stat tiles

    private var statTiles: some View {
        HStack(spacing: 10) {
            statTile(value: allItems.count, label: S.total,  isSelected: activeFilter == .all,    accent: .pantryAccent) {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { activeFilter = .all }
            }
            statTile(value: urgentCount,    label: S.urgent, isSelected: activeFilter == .urgent, accent: .pantryExpired) {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { activeFilter = .urgent }
            }
            statTile(value: freshCount,     label: S.fresh,  isSelected: activeFilter == .fresh,  accent: .pantryFresh) {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { activeFilter = .fresh }
            }
        }
    }

    private func statTile(value: Int, label: String, isSelected: Bool, accent: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Text("\(value)")
                    .font(.title2).bold()
                    .foregroundStyle(isSelected ? .white : accent)
                    .contentTransition(.numericText())
                Text(label)
                    .font(.caption)
                    .foregroundStyle(isSelected ? .white.opacity(0.85) : .secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(isSelected ? accent : Color(.systemBackground))
                    .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isSelected)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Expiring banner

    private var expiringBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.circle.fill")
                .foregroundStyle(Color.pantryExpiring)
            Text(S.expiringWithin3(expiringWithin3Count))
                .font(.subheadline)
                .foregroundStyle(Color.pantryExpiring)
            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color.pantryExpiringBg, in: RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Section header

    private var listSectionHeader: some View {
        HStack {
            Text("\(filtered.count) FÖREMÅL")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Spacer()
            Menu {
                ForEach(ItemSort.allCases, id: \.self) { sort in
                    Button {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                            activeSort = sort
                        }
                    } label: {
                        Label(sort.label, systemImage: activeSort == sort ? "checkmark" : sort.icon)
                    }
                }
            } label: {
                Label(activeSort.label, systemImage: activeSort.icon)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.pantryAccent)
            }
        }
    }

    // MARK: - Empty state

    private var emptyState: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "basket")
                .font(.system(size: 48))
                .foregroundStyle(.tertiary)
            Text(S.emptyPantryTitle).font(.headline)
            Text(S.emptyPantrySub)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button(S.addFirstItem) { showAddFlow = true }
                .buttonStyle(.borderedProminent)
                .tint(.pantryAccent)
            Spacer()
        }
        .padding()
        .frame(maxWidth: .infinity)
    }

    // MARK: - Helpers

    private func logAndDelete(_ item: PantryItem, outcome: LogOutcome) {
        let duration = Calendar.current.dateComponents([.day], from: item.purchaseDate ?? item.expiryDate, to: Date()).day ?? 0
        let log = ConsumptionLog(
            productName: item.name,
            category: item.category,
            addedDate: item.purchaseDate ?? Date(),
            loggedDate: Date(),
            actualDuration: max(0, duration),
            outcome: outcome
        )
        context.insert(log)
        context.delete(item)
        try? context.save()
    }

    private func delete(_ item: PantryItem) {
        context.delete(item)
        try? context.save()
    }
}
