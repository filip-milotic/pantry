import SwiftUI

struct ScanFlowView: View {
    var onSelect: (ItemType) -> Void
    var onReceipt: () -> Void
    var onCancel: () -> Void

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Spacer().frame(height: 40)

                Text(S.hasExpiryQuestion)
                    .font(.title2).bold()
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)

                Spacer().frame(height: 32)

                VStack(spacing: 12) {
                    flowRow(
                        icon: "barcode.viewfinder",
                        iconColor: .pantryAccent,
                        title: S.hasExpiryYes,
                        subtitle: S.hasExpiryYesSub
                    ) { onSelect(.hasDate) }

                    flowRow(
                        icon: "leaf.fill",
                        iconColor: .pantryFresh,
                        title: S.hasExpiryNo,
                        subtitle: S.hasExpiryNoSub
                    ) { onSelect(.freshProduce) }

                    flowRow(
                        icon: "snowflake",
                        iconColor: .pantryFrozen,
                        title: S.frozenItem,
                        subtitle: S.frozenItemSub
                    ) { onSelect(.frozen) }

                    flowRow(
                        icon: "doc.viewfinder",
                        iconColor: .pantryAccent,
                        title: S.scanItem,
                        subtitle: S.readingReceipt
                    ) { onReceipt() }
                }
                .padding(.horizontal, 20)

                Spacer()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(S.addItem)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(S.cancel) { onCancel() }
                        .foregroundStyle(Color.pantryAccent)
                }
            }
        }
    }

    private func flowRow(
        icon: String,
        iconColor: Color,
        title: String,
        subtitle: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 16) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(iconColor.opacity(0.14))
                        .frame(width: 52, height: 52)
                    Image(systemName: icon)
                        .font(.system(size: 22))
                        .foregroundStyle(iconColor)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(16)
            .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
    }
}
