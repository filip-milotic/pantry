import SwiftUI
import SwiftData

struct HomeView: View {
    @Query(sort: \PantryItem.expiryDate) private var allItems: [PantryItem]
    @Environment(\.modelContext) private var context

    @State private var searchText      = ""
    @State private var showAddSheet    = false
    @State private var editingItem: PantryItem? = nil
    @State private var categoryService = CategoryService()

    // Add flow state
    @State private var addItemType: ItemType   = .hasDate
    @State private var showScanner             = false
    @State private var showDateScanner         = false
    @State private var showForm                = false
    @State private var scannedBarcode          = ""
    @State private var scannedProduct: OFFProduct? = nil
    @State private var scannedDate: Date?      = nil

    private var filtered: [PantryItem] {
        let base = allItems.filter { !$0.name.isEmpty }
        if searchText.isEmpty { return base }
        return base.filter {
            $0.name.localizedCaseInsensitiveContains(searchText) ||
            $0.brand.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        Group {
            if filtered.isEmpty {
                emptyState
            } else {
                List {
                    ForEach(filtered) { item in
                        ItemCardView(
                            item: item,
                            onDelete: { delete(item) },
                            onEdit: { editingItem = item }
                        )
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))
                    }
                }
                .listStyle(.plain)
            }
        }
        .navigationTitle(S.pantry)
        .searchable(text: $searchText, prompt: S.searchItems)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { showAddSheet = true } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(item: $editingItem) { item in
            AddItemView(
                itemType: item.isFrozen ? .frozen : (item.estimatedDuration != nil ? .freshProduce : .hasDate),
                initialBarcode: item.barcode,
                initialDate: item.expiryDate,
                onSave: { _ in }
            )
        }
        .confirmationDialog(S.addItem, isPresented: $showAddSheet, titleVisibility: .visible) {
            Button(S.hasExpiryYes) { beginAdd(.hasDate) }
            Button(S.hasExpiryNo)  { beginAdd(.freshProduce) }
            Button(S.frozenItem)   { beginAdd(.frozen) }
            Button(S.cancel, role: .cancel) {}
        }
        .fullScreenCover(isPresented: $showScanner) {
            ScannerView(itemType: addItemType, onBarcode: { code in
                scannedBarcode = code
                showScanner = false
                Task {
                    scannedProduct = await OpenFoodFactsService.lookup(barcode: code)
                    if addItemType == .hasDate { showDateScanner = true }
                    else { showForm = true }
                }
            }, onSkip: {
                showScanner = false
                if addItemType == .hasDate { showDateScanner = true }
                else { showForm = true }
            })
        }
        .fullScreenCover(isPresented: $showDateScanner) {
            DateCompletionView(onDate: { date in
                scannedDate = date
                showDateScanner = false
                showForm = true
            }, onCancel: {
                showDateScanner = false
            })
        }
        .sheet(isPresented: $showForm) {
            AddItemView(
                itemType: addItemType,
                initialBarcode: scannedBarcode,
                initialProduct: scannedProduct,
                initialDate: scannedDate,
                onSave: { _ in }
            )
        }
    }

    private func beginAdd(_ type: ItemType) {
        addItemType = type
        scannedBarcode = ""
        scannedProduct = nil
        scannedDate = nil
        showScanner = true
    }

    private func delete(_ item: PantryItem) {
        context.delete(item)
        try? context.save()
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "refrigerator")
                .font(.system(size: 48))
                .foregroundStyle(.tertiary)
            Text(S.emptyPantryTitle).font(.headline)
            Text(S.emptyPantrySub)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button(S.addFirstItem) { showAddSheet = true }
                .buttonStyle(.borderedProminent)
        }
        .padding()
    }
}
