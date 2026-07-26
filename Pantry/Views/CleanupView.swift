import SwiftUI
import SwiftData

// MARK: - CleanupView

struct CleanupView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var remaining: [PantryItem]
    @State private var dragOffset: CGSize = .zero
    private let totalCount: Int

    init(items: [PantryItem]) {
        let sorted = items.sorted {
            Self.urgency($0.expiryStatus) < Self.urgency($1.expiryStatus)
        }
        _remaining = State(initialValue: sorted)
        totalCount = sorted.count
    }

    private static func urgency(_ s: ExpiryStatus) -> Int {
        switch s { case .good: 0; case .warning: 1; case .critical: 2; case .expired: 3 }
    }

    private var progress: Double {
        totalCount == 0 ? 1 : Double(totalCount - remaining.count) / Double(totalCount)
    }

    var body: some View {
        ZStack {
            Color.pantryBg.ignoresSafeArea()

            if totalCount == 0 {
                emptyState
            } else {
                VStack(spacing: 0) {
                    headerBar
                    progressBar
                        .padding(.horizontal, 24)
                        .padding(.top, 10)

                    if remaining.isEmpty {
                        Spacer()
                        doneView
                        Spacer()
                    } else {
                        Spacer(minLength: 20)
                        cardStack
                        Spacer(minLength: 20)
                        actionHints
                            .padding(.bottom, 52)
                    }
                }
            }
        }
        .animation(.spring(response: 0.45, dampingFraction: 0.82), value: remaining.isEmpty)
    }

    // MARK: - Header

    private var headerBar: some View {
        HStack {
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.pantryTextMuted)
                    .frame(width: 34, height: 34)
                    .background(Color.primary.opacity(0.07), in: Circle())
            }
            .buttonStyle(.plain)

            Spacer()

            VStack(spacing: 2) {
                Text(S.cleanup)
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(Color.pantryText)

                if !remaining.isEmpty {
                    Text("\(totalCount - remaining.count) / \(totalCount)")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Color.pantryTextMuted)
                        .contentTransition(.numericText())
                        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: remaining.count)
                }
            }

            Spacer()
            Color.clear.frame(width: 34, height: 34)
        }
        .padding(.horizontal, 20)
        .padding(.top, 20)
        .padding(.bottom, 8)
    }

    // MARK: - Progress bar

    private var progressBar: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.primary.opacity(0.08)).frame(height: 4)
                Capsule()
                    .fill(Color.pantryAccent)
                    .frame(width: geo.size.width * progress, height: 4)
                    .animation(.spring(response: 0.42, dampingFraction: 0.8), value: progress)
            }
        }
        .frame(height: 4)
    }

    // MARK: - Card stack

    private var cardStack: some View {
        ZStack {
            ForEach(Array(remaining.suffix(3).enumerated()), id: \.element.id) { idx, item in
                let cardCount = min(remaining.count, 3)
                let depth = cardCount - 1 - idx
                let isTop = depth == 0

                CleanupCardView(item: item)
                    .offset(
                        x: isTop ? dragOffset.width : 0,
                        y: isTop ? dragOffset.height * 0.12 : CGFloat(depth) * 10
                    )
                    .scaleEffect(1.0 - CGFloat(depth) * 0.045)
                    .rotationEffect(isTop ? .degrees(Double(dragOffset.width) / 22) : .zero)
                    .overlay { if isTop { swipeLabels } }
                    .gesture(isTop ? swipeGesture : nil)
                    .zIndex(Double(cardCount - depth))
                    .animation(.spring(response: 0.42, dampingFraction: 0.82), value: remaining.count)
            }
        }
        .padding(.horizontal, 20)
    }

    // MARK: - Swipe labels (overlaid on top card)

    private var swipeLabels: some View {
        let ratio = min(abs(dragOffset.width) / 80, 1.0)
        let goingRight = dragOffset.width > 0

        return ZStack(alignment: .top) {
            HStack {
                Spacer()
                Label(S.cleanupKeep, systemImage: "checkmark")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Color.pantryFresh, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .opacity(goingRight ? Double(ratio) : 0)
                    .padding(.top, 24)
                    .padding(.trailing, 18)
            }

            HStack {
                Label(S.cleanupDiscard, systemImage: "trash")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Color.pantryExpired, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .opacity(!goingRight ? Double(ratio) : 0)
                    .padding(.top, 24)
                    .padding(.leading, 18)
                Spacer()
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    // MARK: - Gesture

    private var swipeGesture: some Gesture {
        DragGesture(minimumDistance: 10)
            .onChanged { v in dragOffset = v.translation }
            .onEnded { v in
                if abs(v.translation.width) > 110 {
                    completeSwipe(keep: v.translation.width > 0)
                } else {
                    withAnimation(.spring(response: 0.38, dampingFraction: 0.7)) {
                        dragOffset = .zero
                    }
                }
            }
    }

    private func completeSwipe(keep: Bool) {
        guard let item = remaining.last else { return }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()

        withAnimation(.spring(response: 0.33, dampingFraction: 0.75)) {
            dragOffset = CGSize(width: keep ? 600 : -600, height: dragOffset.height)
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
            if !keep { modelContext.delete(item) }
            withAnimation(.spring(response: 0.42, dampingFraction: 0.82)) {
                remaining.removeLast()
                dragOffset = .zero
            }
        }
    }

    // MARK: - Bottom action hints

    private var actionHints: some View {
        HStack {
            HStack(spacing: 6) {
                Image(systemName: "trash.fill")
                Text(S.cleanupDiscard)
            }
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(Color.pantryExpired)

            Spacer()

            HStack(spacing: 6) {
                Text(S.cleanupKeep)
                Image(systemName: "checkmark.circle.fill")
            }
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(Color.pantryFresh)
        }
        .padding(.horizontal, 40)
    }

    // MARK: - Done state

    private var doneView: some View {
        VStack(spacing: 20) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 76))
                .foregroundStyle(Color.pantryFresh)
                .symbolEffect(.bounce)

            VStack(spacing: 6) {
                Text(S.cleanupDoneTitle)
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(Color.pantryText)

                Text(S.cleanupDoneSub)
                    .font(.subheadline)
                    .foregroundStyle(Color.pantryTextMuted)
            }

            Button { dismiss() } label: {
                Text(S.close)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Color.pantryOnAccent)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(
                        Color.pantryAccent,
                        in: RoundedRectangle(cornerRadius: Theme.Radius.button, style: .continuous)
                    )
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 40)
            .padding(.top, 8)
        }
        .transition(.opacity.combined(with: .scale(scale: 0.92)))
    }

    // MARK: - Empty state

    private var emptyState: some View {
        VStack(spacing: 20) {
            Image(systemName: "sparkles")
                .font(.system(size: 64, weight: .thin))
                .foregroundStyle(Color.pantryAccent)

            VStack(spacing: 6) {
                Text(S.cleanupEmpty)
                    .font(.title3.bold())
                    .foregroundStyle(Color.pantryText)

                Text(S.cleanupEmptySub)
                    .font(.subheadline)
                    .foregroundStyle(Color.pantryTextMuted)
            }

            Button { dismiss() } label: {
                Text(S.close)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Color.pantryOnAccent)
                    .padding(.horizontal, 32)
                    .frame(height: 48)
                    .background(Color.pantryAccent, in: Capsule())
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - CleanupCardView

struct CleanupCardView: View {
    let item: PantryItem

    private var daysLeft: Int {
        item.estimatedDaysRemaining ?? item.daysUntilExpiry
    }

    var body: some View {
        VStack(spacing: 0) {
            iconArea
            infoArea
        }
        .background(Color.pantrySurface)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(Color.pantrySep, lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.10), radius: 24, x: 0, y: 10)
    }

    private var iconArea: some View {
        ZStack {
            freshnessBgColor(for: daysLeft).opacity(0.4)
            Image(systemName: symbol)
                .font(.system(size: 80, weight: .thin))
                .foregroundStyle(freshnessColor(for: daysLeft))
        }
        .frame(maxWidth: .infinity)
        .frame(height: 210)
        .clipShape(
            UnevenRoundedRectangle(
                topLeadingRadius: 24,
                bottomLeadingRadius: 0,
                bottomTrailingRadius: 0,
                topTrailingRadius: 24,
                style: .continuous
            )
        )
    }

    private var infoArea: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(item.name)
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(Color.pantryText)
                .lineLimit(2)
                .minimumScaleFactor(0.75)

            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 8) {
                    if !item.category.isEmpty {
                        PBadge(label: item.category, days: daysLeft, size: .lg)
                    }

                    if !item.expiryDateUnknown {
                        HStack(spacing: 5) {
                            Image(systemName: "calendar")
                                .font(.system(size: 12))
                                .foregroundStyle(Color.pantryTextMuted)
                            Text("\(S.expiryDate): \(item.expiryDate.pantryDisplayString())")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(Color.pantryTextMuted)
                        }
                    }
                }

                Spacer(minLength: 12)

                PDaysLeftView(days: daysLeft, size: .xl)
            }
        }
        .padding(20)
    }

    private var symbol: String {
        if item.noExpiryDate      { return "leaf.fill" }
        if !item.category.isEmpty { return PantryShared.categorySymbol(for: item.category) }
        return "basket.fill"
    }
}
