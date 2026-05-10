import SwiftUI
import SwiftData

struct AddItemView: View {
    let itemType: ItemType
    var initialBarcode: String = ""
    var initialProduct: OFFProduct? = nil
    var initialDate: Date? = nil
    var onSave: (PantryItem) -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var categoryService = CategoryService()

    // Form fields
    @State private var name        = ""
    @State private var brand       = ""
    @State private var categoryID  = ""
    @State private var quantity    = 1
    @State private var expiryDate  = Date()
    @State private var isFrozen    = false
    @State private var selectedDuration = 7

    // Navigation
    @State private var showDateScanner    = false
    @State private var showCategoryPicker = false

    private var chips: [Int] { CategoryDefaults.shelfLifeChips(for: categoryID) }

    var body: some View {
        NavigationStack {
            Form {
                // Product section
                Section(S.productSection) {
                    TextField(S.namePlaceholder, text: $name)
                    TextField(S.brandOptional, text: $brand)
                    Button {
                        showCategoryPicker = true
                    } label: {
                        HStack {
                            Text(categoryID.isEmpty ? S.categoryOptional : categoryID)
                                .foregroundStyle(categoryID.isEmpty ? .secondary : .primary)
                            Spacer()
                            Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                        }
                    }
                }

                // Best Before — packaged only
                if itemType == .hasDate {
                    Section(S.bestBefore) {
                        HStack {
                            Image(systemName: "calendar").foregroundStyle(.secondary)
                            Text(expiryDate, format: .dateTime.day().month(.wide).year())
                                .foregroundStyle(.primary)
                            Spacer()
                            Button(S.scanAgain) { showDateScanner = true }
                                .font(.caption)
                                .foregroundStyle(Color.accentColor)
                        }
                    }
                }

                // Freshness — fresh produce only
                if itemType == .freshProduce {
                    Section(S.freshnessSection) {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(chips, id: \.self) { days in
                                    Button {
                                        selectedDuration = days
                                    } label: {
                                        Text(S.daysUnit(days))
                                            .font(.subheadline)
                                            .padding(.horizontal, 14)
                                            .padding(.vertical, 8)
                                            .background(
                                                selectedDuration == days
                                                    ? Color.accentColor
                                                    : Color(.secondarySystemFill),
                                                in: Capsule()
                                            )
                                            .foregroundStyle(selectedDuration == days ? .black : .primary)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.vertical, 4)
                        }
                        Text(S.triageProduceNote).font(.caption).foregroundStyle(.secondary)
                    }
                }

                // Quantity
                Section(S.quantitySection) {
                    Stepper(S.quantityLabel(quantity), value: $quantity, in: 1...99)
                }

                // Freeze toggle — not for items already declared frozen
                if itemType != .frozen {
                    Section {
                        Toggle(isOn: $isFrozen) {
                            Label(S.putInFreezer, systemImage: "snowflake")
                        }
                        if isFrozen {
                            Text(S.putInFreezerSub).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .navigationTitle(S.addItem)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(S.cancel) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(S.save) { saveItem() }
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .sheet(isPresented: $showCategoryPicker) {
                CategoryPickerSheet(selectedCategory: $categoryID, service: categoryService)
            }
            .fullScreenCover(isPresented: $showDateScanner) {
                DateCompletionView(onDate: { date in
                    expiryDate = date
                    showDateScanner = false
                }, onCancel: { showDateScanner = false })
            }
            .onAppear { populate() }
        }
    }

    private func populate() {
        if let p = initialProduct {
            name       = p.name
            brand      = p.brand
            categoryID = p.category
        }
        if let d = initialDate { expiryDate = d }
        if itemType == .frozen { isFrozen = true }
        let chips = CategoryDefaults.shelfLifeChips(for: categoryID)
        let idx   = CategoryDefaults.defaultChipIndex(for: categoryID)
        selectedDuration = chips.indices.contains(idx) ? chips[idx] : 7
    }

    private func saveItem() {
        let trimmedName = name.trimmingCharacters(in: .whitespaces)
        let now = Date()
        let resolvedExpiry: Date
        if itemType == .freshProduce {
            resolvedExpiry = Calendar.current.date(byAdding: .day, value: selectedDuration, to: now) ?? now
        } else {
            resolvedExpiry = expiryDate
        }
        let item = PantryItem(
            name: trimmedName,
            expiryDate: resolvedExpiry,
            barcode: initialBarcode,
            brand: brand,
            category: categoryID,
            quantity: quantity,
            estimatedDuration: itemType == .freshProduce ? selectedDuration : nil,
            noExpiryDate: itemType == .frozen,
            isFrozen: isFrozen || itemType == .frozen,
            source: initialBarcode.isEmpty ? "manual" : "barcode",
            purchaseDate: now
        )
        if isFrozen || itemType == .frozen {
            item.frozenDate = now
            item.originalExpiryDate = resolvedExpiry
        }
        context.insert(item)
        try? context.save()
        onSave(item)
        dismiss()
    }
}
