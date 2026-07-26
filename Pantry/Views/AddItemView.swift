import SwiftUI
import SwiftData

struct AddItemView: View {
    let itemType: ItemType
    var initialBarcode: String = ""
    var initialProduct: OFFProduct? = nil
    var initialDate: Date? = nil
    /// False when pushed inside an existing NavigationStack (the add flow);
    /// true when presented standalone as a sheet (editing from the list).
    var embedInNavigationStack: Bool = true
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
    /// nil follows the global preference from Settings.
    @State private var dateMode: DateModePreference? = nil
    @State private var scannedBarcode = ""

    // Navigation
    @State private var showDateScanner    = false
    @State private var showCategoryPicker = false
    @State private var showScanner        = false

    private var chips: [Int] { CategoryDefaults.shelfLifeChips(for: categoryID) }

    /// Fresh produce has no barcode, so it never offers a scan shortcut.
    private var canScan: Bool { itemType != .freshProduce }

    var body: some View {
        if embedInNavigationStack {
            NavigationStack { form }
        } else {
            form
        }
    }

    private var form: some View {
        Group {
            Form {
                // Scan shortcut
                if canScan {
                    Section {
                        Button { showScanner = true } label: {
                            HStack(spacing: 14) {
                                Image(systemName: "barcode.viewfinder")
                                    .font(.system(size: 22, weight: .medium))
                                    .foregroundStyle(Color.pantryAccent)
                                    .frame(width: 44, height: 44)
                                    .background(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .fill(Color.pantryAccentBg)
                                    )
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(S.scanProduct)
                                        .font(.body.weight(.semibold))
                                        .foregroundStyle(Color.pantryAccent)
                                    Text(itemType == .frozen ? S.scanBarcodeOnlyHint : S.scanBothHint)
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(.tertiary)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }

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
                        DatePicker(
                            S.bestBefore,
                            selection: $expiryDate,
                            displayedComponents: .date
                        )
                        .datePickerStyle(.wheel)
                        .labelsHidden()
                        .frame(maxWidth: .infinity)

                        HStack(spacing: 10) {
                            ForEach([3, 7, 14, 30], id: \.self) { days in
                                Button {
                                    UISelectionFeedbackGenerator().selectionChanged()
                                    withAnimation(.easeOut(duration: 0.2)) {
                                        expiryDate = Calendar.current.date(
                                            byAdding: .day, value: days, to: Date()
                                        ) ?? expiryDate
                                    }
                                } label: {
                                    Text(S.daysChip(days))
                                        .font(.subheadline)
                                        .foregroundStyle(Color.pantryAccent)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 9)
                                        .background(Capsule().fill(Color.pantryAccentBg))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                    }
                }

                // Frozen items are stored without an expiry date
                if itemType == .frozen {
                    Section(S.frozenStorage) {
                        HStack(spacing: 12) {
                            Image(systemName: "snowflake")
                                .font(.system(size: 20))
                                .foregroundStyle(Color.pantryFrozen)
                            Text(S.frozenStorageSub)
                                .foregroundStyle(Color.pantryFrozen)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        HStack {
                            Text(S.bestBefore)
                            Spacer()
                            Text(S.neverExpires).foregroundStyle(.secondary)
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

                // Display mode
                Section {
                    Picker(S.displayModeSection, selection: $dateMode) {
                        Text(S.globalSetting).tag(DateModePreference?.none)
                        ForEach(DateModePreference.allCases, id: \.self) { mode in
                            Text(S.dateModeTitle(mode)).tag(DateModePreference?.some(mode))
                        }
                    }
                } header: {
                    Text(S.displayModeSection)
                } footer: {
                    Text(S.displayModeFooter)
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
                // When pushed, the stack's own back button already covers this.
                if embedInNavigationStack {
                    ToolbarItem(placement: .cancellationAction) { Button(S.cancel) { dismiss() } }
                }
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
            .fullScreenCover(isPresented: $showScanner) {
                ScannerView(itemType: itemType) { code, date in
                    showScanner = false
                    if let date { expiryDate = date }
                    guard let code, !code.isEmpty else { return }
                    scannedBarcode = code
                    Task { applyLookup(await OpenFoodFactsService.lookup(barcode: code)) }
                }
            }
            .onAppear { populate() }
        }
    }

    private func applyLookup(_ product: OFFProduct?) {
        guard let product else { return }
        if name.isEmpty       { name       = product.name }
        if brand.isEmpty      { brand      = product.brand }
        if categoryID.isEmpty { categoryID = product.category }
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
        let barcode = scannedBarcode.isEmpty ? initialBarcode : scannedBarcode
        let item = PantryItem(
            name: trimmedName,
            expiryDate: resolvedExpiry,
            barcode: barcode,
            brand: brand,
            category: categoryID,
            quantity: quantity,
            estimatedDuration: itemType == .freshProduce ? selectedDuration : nil,
            dateMode: dateMode,
            noExpiryDate: itemType == .frozen,
            isFrozen: isFrozen || itemType == .frozen,
            source: barcode.isEmpty ? "manual" : "barcode",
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
