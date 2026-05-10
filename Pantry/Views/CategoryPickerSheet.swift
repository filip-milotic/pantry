import SwiftUI

struct CategoryPickerSheet: View {
    @Binding var selectedCategory: String
    @Bindable var service: CategoryService
    @Environment(\.dismiss) private var dismiss
    @State private var customText = ""
    @State private var showCustom  = false

    private var visibleCategories: [PantryCategory] {
        service.categories.filter(\.isVisible).sorted { $0.sortOrder < $1.sortOrder }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(visibleCategories) { cat in
                        Button {
                            selectedCategory = cat.id
                            dismiss()
                        } label: {
                            HStack {
                                Text(cat.displayName)
                                    .foregroundStyle(.primary)
                                Spacer()
                                if selectedCategory == cat.id {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(.accent)
                                }
                            }
                        }
                    }
                }

                Section(S.catCustomHeader) {
                    if showCustom {
                        TextField(S.catCustomPlaceholder, text: $customText)
                        Button(S.catCustomUse) {
                            let trimmed = customText.trimmingCharacters(in: .whitespaces)
                            guard !trimmed.isEmpty else { return }
                            selectedCategory = trimmed
                            dismiss()
                        }
                        .disabled(customText.trimmingCharacters(in: .whitespaces).isEmpty)
                    } else {
                        Button(S.catAddCustom) { showCustom = true }
                    }
                }
            }
            .navigationTitle(S.catPickerTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(S.cancel) { dismiss() }
                }
            }
        }
    }
}
