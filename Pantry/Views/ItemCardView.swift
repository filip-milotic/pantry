import SwiftUI
import SwiftData

struct ItemCardView: View {
    let item: PantryItem
    var isHighlighted: Bool = false
    var onDelete: () -> Void = {}
    var onEdit: () -> Void = {}

    @AppStorage(PantryShared.dateModePreferenceKey, store: PantryShared.sharedDefaults)
    private var dateModeRaw = DateModePreference.estimatedDaysLeft.rawValue

    private var daysLeft: Int {
        item.estimatedDaysRemaining ?? item.daysUntilExpiry
    }

    private var rowShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: 16, style: .continuous)
    }

    var body: some View {
        cardContent
            .contentShape(.contextMenuPreview, rowShape)
            .contentShape(rowShape)
            .contextMenu {
                Button { onEdit() } label: { Label(S.editItem, systemImage: "pencil") }
                Button { onDelete() } label: { Label(S.addToShoppingList, systemImage: "cart.badge.plus") }
                Divider()
                Button(role: .destructive) { onDelete() } label: { Label(S.delete, systemImage: "trash") }
            }
    }

    // MARK: - Card

    private var cardContent: some View {
        HStack(spacing: 14) {
            thumbnail

            VStack(alignment: .leading, spacing: 4) {
                Text(item.name)
                    .font(.headline)
                    .foregroundStyle(Color.pantryText)
                    .lineLimit(1)

                metaLine
            }

            Spacer(minLength: 0)

            if item.expiryDateUnknown {
                missingDateBadge
            } else {
                PDaysLeftView(days: daysLeft, size: .md)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color.pantrySurface, in: rowShape)
        .overlay {
            rowShape.strokeBorder(
                isHighlighted ? Color.pantryAccent.opacity(0.45) : Color.pantrySep,
                lineWidth: isHighlighted ? 1.5 : 0.75
            )
        }
        .shadow(
            color: isHighlighted
                ? Color.pantryAccent.opacity(0.18)
                : Color(UIColor(white: 0.08, alpha: 1)).opacity(0.06),
            radius: isHighlighted ? 14 : 4,
            x: 0,
            y: isHighlighted ? 4 : 1
        )
        .clipShape(rowShape)
        .accessibilityElement(children: .combine)
    }

    // MARK: - Thumbnail

    private var thumbnail: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(thumbnailBg)
                .frame(width: 44, height: 44)

            Image(systemName: thumbnailSymbol)
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(thumbnailColor)
        }
    }

    private var thumbnailSymbol: String {
        if item.isFrozen          { return "snowflake" }
        if item.noExpiryDate      { return "leaf.fill" }
        if item.expiryDateUnknown { return "calendar.badge.exclamationmark" }
        if !item.category.isEmpty { return PantryShared.categorySymbol(for: item.category) }
        return "basket.fill"
    }

    private var thumbnailColor: Color {
        if item.expiryDateUnknown { return .pantrySoon }
        if item.isFrozen          { return Color(hex: "#5AC8FA") }
        return freshnessColor(for: daysLeft)
    }

    private var thumbnailBg: Color {
        if item.expiryDateUnknown { return .pantrySoonBg }
        if item.isFrozen          { return Color(hex: "#5AC8FA").opacity(0.14) }
        return freshnessBgColor(for: daysLeft)
    }

    // MARK: - Meta line

    private var metaLine: some View {
        HStack(spacing: 5) {
            if !item.expiryDateUnknown && !item.isFrozen {
                Circle()
                    .fill(freshnessColor(for: daysLeft))
                    .frame(width: 6, height: 6)
            }

            let meta = item.category.isEmpty ? item.brand : item.category
            if !meta.isEmpty {
                Text(meta)
                    .font(.footnote)
                    .foregroundStyle(Color.pantryTextMuted)
                    .lineLimit(1)
            }

            if item.quantity > 1 {
                Text("· ×\(item.quantity)")
                    .font(.footnote)
                    .foregroundStyle(Color.pantryTextMuted)
            }

            if !item.expiryDateUnknown && !item.isFrozen {
                Text("·")
                    .font(.footnote)
                    .foregroundStyle(Color.pantryTextDim)

                Text(item.expiryDate.pantryDisplayString())
                    .font(.footnote)
                    .foregroundStyle(Color.pantryTextDim)
                    .lineLimit(1)
            }
        }
    }

    // MARK: - Missing-date badge

    private var missingDateBadge: some View {
        VStack(spacing: 2) {
            Image(systemName: "calendar.badge.exclamationmark")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(Color.pantrySoon)
            Text(S.dateMissing)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(Color.pantrySoon)
        }
        .frame(minWidth: 44)
    }
}

// MARK: - PDaysLeftView

struct PDaysLeftView: View {
    let days: Int
    var size: Size = .md

    enum Size {
        case sm, md, lg, xl
        var numeralSize: CGFloat { switch self { case .sm: 20; case .md: 28; case .lg: 40; case .xl: 56 } }
        var labelSize: CGFloat   { switch self { case .sm: 10; case .md: 11; case .lg: 13; case .xl: 15 } }
        var minWidth: CGFloat    { switch self { case .sm: 38; case .md: 44; case .lg: 56; case .xl: 72 } }
    }

    private var color: Color {
        if days < 0  { return .pantryExpired }
        if days <= 2 { return .pantryExpiring }
        if days <= 5 { return .pantrySoon }
        return .pantryFresh
    }

    private var numeralText: String {
        days == 0 ? "·" : "\(abs(days))"
    }

    private var labelText: String {
        if days < 0  { return S.unitDaysAgo }
        if days == 0 { return S.cardToday }
        return S.unitDaysLeft
    }

    var body: some View {
        VStack(spacing: 1) {
            Text(numeralText)
                .font(.system(size: size.numeralSize, weight: .semibold))
                .monospacedDigit()
                .tracking(-1.2)
                .foregroundStyle(color)
                .contentTransition(.numericText())

            Text(labelText)
                .font(.system(size: size.labelSize, weight: .medium))
                .foregroundStyle(color.opacity(0.8))
                .lineLimit(1)
        }
        .frame(minWidth: size.minWidth)
        .multilineTextAlignment(.center)
    }
}

// MARK: - PPip

struct PPip: View {
    let days: Int
    var diameter: CGFloat = 8

    var body: some View {
        Circle()
            .fill(freshnessColor(for: days))
            .frame(width: diameter, height: diameter)
    }
}

// MARK: - PBadge

struct PBadge: View {
    enum BadgeSize { case sm, md, lg
        var height: CGFloat  { switch self { case .sm: 18; case .md: 22; case .lg: 26 } }
        var fontSize: CGFloat { switch self { case .sm: 11; case .md: 12; case .lg: 13 } }
        var hPad: CGFloat    { switch self { case .sm: 7;  case .md: 9;  case .lg: 10 } }
    }

    let label: String
    let days: Int
    var size: BadgeSize = .md

    var body: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(freshnessColor(for: days))
                .frame(width: 5, height: 5)
            Text(label)
                .font(.system(size: size.fontSize, weight: .semibold))
                .foregroundStyle(freshnessColor(for: days))
        }
        .padding(.horizontal, size.hPad)
        .frame(height: size.height)
        .background(freshnessBgColor(for: days), in: Capsule())
    }
}

// MARK: - Color(hex:)

extension Color {
    init(hex string: String) {
        let h = string.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: h).scanHexInt64(&int)
        let r = Double((int >> 16) & 0xFF) / 255
        let g = Double((int >> 8)  & 0xFF) / 255
        let b = Double(int         & 0xFF) / 255
        self.init(red: r, green: g, blue: b)
    }
}
