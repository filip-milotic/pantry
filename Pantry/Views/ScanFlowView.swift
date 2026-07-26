import SwiftUI

struct ScanFlowView: View {
    let onSelect: (ItemType) -> Void
    let onReceipt: () -> Void
    let onCancel: () -> Void

    @State private var pressedRow: Int? = nil

    var body: some View {
        ZStack {
            Color(.systemGroupedBackground).ignoresSafeArea()

            VStack(spacing: 0) {
                // Nav bar
                HStack {
                    Button(action: onCancel) {
                        Text(S.cancel)
                            .foregroundStyle(.tint)
                    }
                    Spacer()
                    Text(S.addItem)
                        .font(.headline)
                    Spacer()
                    Color.clear.frame(width: 60)
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 4)

                Spacer()

                VStack(spacing: 0) {
                    Text(S.hasExpiryQuestion)
                        .font(.title2.bold())
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                        .padding(.bottom, 28)

                    VStack(spacing: 10) {
                        row(index: 0,
                            icon: "barcode.viewfinder",
                            iconColor: .pantryAccent,
                            iconBg: .pantryAccentBg,
                            title: S.hasExpiryYes,
                            subtitle: S.hasExpiryYesSub
                        ) { onSelect(.hasDate) }

                        row(index: 1,
                            icon: "leaf.fill",
                            iconColor: .pantryFresh,
                            iconBg: .pantryFreshBg,
                            title: S.hasExpiryNo,
                            subtitle: S.hasExpiryNoSub
                        ) { onSelect(.freshProduce) }

                        row(index: 2,
                            icon: "snowflake",
                            iconColor: .pantryFrozen,
                            iconBg: .pantryFrozenBg,
                            title: S.frozenItem,
                            subtitle: S.frozenItemSub
                        ) { onSelect(.frozen) }

                        row(index: 3,
                            icon: "doc.viewfinder",
                            iconColor: .pantryExpiring,
                            iconBg: .pantryExpiringBg,
                            title: S.scanReceipt,
                            subtitle: S.scanReceiptSub
                        ) { onReceipt() }
                    }
                    .padding(.horizontal, 20)
                }

                Spacer()
                Spacer()
            }
        }
    }

    private func row(
        index: Int,
        icon: String,
        iconColor: Color,
        iconBg: Color,
        title: String,
        subtitle: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 16) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(iconBg)
                        .frame(width: 54, height: 54)
                    Image(systemName: icon)
                        .font(.system(size: 23, weight: .medium))
                        .foregroundStyle(iconColor)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color(.tertiaryLabel))
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color(.secondarySystemGroupedBackground))
            )
            .scaleEffect(pressedRow == index ? 0.97 : 1.0)
        }
        .buttonStyle(.plain)
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    withAnimation(.easeOut(duration: 0.1)) { pressedRow = index }
                }
                .onEnded { _ in
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { pressedRow = nil }
                }
        )
    }
}
