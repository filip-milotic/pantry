import SwiftUI
import SwiftData

struct ReceiptTriageView: View {
    let items: [PantryItem]
    var onComplete: () -> Void

    @Environment(\.modelContext) private var context
    @State private var currentIndex = 0
    @State private var showDateScanner = false

    private var needsDateItems: [PantryItem] {
        items.filter { $0.needsDateTriage }
    }

    private var currentItem: PantryItem? {
        guard currentIndex < needsDateItems.count else { return nil }
        return needsDateItems[currentIndex]
    }

    var body: some View {
        NavigationStack {
            Group {
                if let item = currentItem {
                    triageItemView(item)
                } else {
                    completionView
                }
            }
            .navigationTitle(S.triageTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(S.cancel) { signalAndClose() }
                }
            }
        }
        .fullScreenCover(isPresented: $showDateScanner) {
            if let item = currentItem {
                DateCompletionView(onDate: { date in
                    item.expiryDate = date
                    item.needsDateTriage = false
                    try? context.save()
                    showDateScanner = false
                    advance()
                }, onCancel: { showDateScanner = false })
            }
        }
    }

    // MARK: - Triage item

    @ViewBuilder
    private func triageItemView(_ item: PantryItem) -> some View {
        VStack(spacing: 24) {
            Text(S.triageProgress(currentIndex + 1, needsDateItems.count))
                .font(.caption).foregroundStyle(.secondary)

            Text(item.name).font(.title2).bold()

            VStack(spacing: 12) {
                Button {
                    showDateScanner = true
                } label: {
                    Label(S.scanExpiryDate, systemImage: "camera")
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(.green.opacity(0.15), in: RoundedRectangle(cornerRadius: Theme.Radius.button))
                        .foregroundStyle(.green)
                }

                let chips = CategoryDefaults.shelfLifeChips(for: item.category)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        ForEach(chips, id: \.self) { days in
                            Button {
                                let expiry = Calendar.current.date(byAdding: .day, value: days, to: Date()) ?? Date()
                                item.expiryDate        = expiry
                                item.estimatedDuration = days
                                item.needsDateTriage   = false
                                try? context.save()
                                advance()
                            } label: {
                                Text(S.daysUnit(days))
                                    .padding(.horizontal, 14).padding(.vertical, 8)
                                    .background(Color(.secondarySystemFill), in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                Button {
                    item.isFrozen        = true
                    item.noExpiryDate    = true
                    item.needsDateTriage = false
                    try? context.save()
                    advance()
                } label: {
                    Label(S.triageFrozenTitle, systemImage: "snowflake")
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(.blue.opacity(0.1), in: RoundedRectangle(cornerRadius: Theme.Radius.button))
                        .foregroundStyle(.blue)
                }

                Button(role: .destructive) {
                    context.delete(item)
                    try? context.save()
                    advance()
                } label: {
                    Text(S.triageSkipTitle).foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal)

            Spacer()
        }
        .padding(.top)
    }

    // MARK: - Completion

    private var completionView: some View {
        VStack(spacing: 24) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 60)).foregroundStyle(.green)
            Text(S.triageCompletionTitle).font(.title).bold()
            Text(S.triageCompletionSaved(items.count))
                .foregroundStyle(.secondary)
            Button(S.triageGoToPantry) { signalAndClose() }
                .buttonStyle(.borderedProminent)
        }
    }

    // MARK: - Helpers

    private func advance() {
        currentIndex += 1
    }

    private func signalAndClose() {
        PantryShared.sharedDefaults?.set(true, forKey: PantryShared.Keys.shouldOpenPantryTab)
        onComplete()
    }
}
