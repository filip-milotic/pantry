import SwiftUI

struct CategorySettingsView: View {
    @Bindable var service: CategoryService

    @State private var showingAdd = false
    @State private var newName = ""
    @State private var deleteTarget: PantryCategory?

    private var sorted: [PantryCategory] {
        service.categories.sorted { $0.sortOrder < $1.sortOrder }
    }

    var body: some View {
        List {
            Section {
                ForEach(sorted) { cat in
                    row(cat)
                        .deleteDisabled(cat.isSystem)
                }
                .onMove { from, to in
                    service.move(in: sorted, fromOffsets: from, toOffset: to)
                }
                .onDelete { offsets in
                    for i in offsets {
                        let cat = sorted[i]
                        if !cat.isSystem { deleteTarget = cat }
                    }
                }
            } header: {
                Text(S.catSettingsHeader)
            } footer: {
                Text(S.catSettingsFooter)
            }

            Section {
                Button {
                    showingAdd = true
                } label: {
                    Label(S.catAddCustom, systemImage: "plus.circle")
                        .foregroundStyle(Color.pantryAccent)
                }
            }
        }
        .navigationTitle(S.catSettingsTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                EditButton()
                    .tint(Color.pantryAccent)
            }
        }
        .alert(S.catAddCustom, isPresented: $showingAdd) {
            TextField(S.namePlaceholder, text: $newName)
                .autocorrectionDisabled()
            Button(S.add) {
                service.addCustom(name: newName)
                newName = ""
            }
            Button(S.cancel, role: .cancel) { newName = "" }
        }
        .alert(S.catDeleteWarning, isPresented: Binding(
            get: { deleteTarget != nil },
            set: { if !$0 { deleteTarget = nil } }
        )) {
            Button(S.delete, role: .destructive) {
                if let cat = deleteTarget { service.deleteCustom(id: cat.id) }
                deleteTarget = nil
            }
            Button(S.cancel, role: .cancel) { deleteTarget = nil }
        } message: {
            Text(S.catDeleteMessage)
        }
    }

    @ViewBuilder
    private func row(_ cat: PantryCategory) -> some View {
        HStack(spacing: 12) {
            Button {
                service.setVisibility(id: cat.id, visible: !cat.isVisible)
            } label: {
                Image(systemName: cat.isVisible ? "eye.fill" : "eye.slash")
                    .font(.system(size: 15))
                    .foregroundStyle(cat.isVisible ? Color.pantryAccent : Color.pantryTextMuted)
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(.plain)

            Text(cat.displayName)
                .foregroundStyle(cat.isVisible ? Color.pantryText : Color.pantryTextMuted)

            Spacer()

            if !cat.isSystem {
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Color.pantryTextDim)
            }
        }
        .contentShape(Rectangle())
    }
}
