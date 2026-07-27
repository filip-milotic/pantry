import SwiftUI

/// One suggestion, as a tappable card. Chips carry the whole have/need story —
/// green for what's in the pantry, muted for what isn't.
struct RecipeCardView: View {
    let suggestion: RecipeSuggestion

    private var recipe: Recipe { suggestion.recipe }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header

            if !rescueLine.isEmpty {
                Text(rescueLine)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color.pantryExpiring)
            }

            if !recipe.blurb.resolved.isEmpty {
                Text(recipe.blurb.resolved)
                    .font(.system(size: 14))
                    .foregroundStyle(Color.pantryTextMuted)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if !suggestion.matched.isEmpty || !suggestion.missing.isEmpty {
                chips
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Color.pantrySurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color.pantrySep, lineWidth: 1)
        )
        .contentShape(Rectangle())
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(recipe.name.resolved)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Color.pantryText)
                .multilineTextAlignment(.leading)

            if recipe.isGenerated {
                Text(S.recipeGeneratedBadge)
                    .font(.system(size: 10, weight: .bold))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.pantryAccentBg, in: Capsule())
                    .foregroundStyle(Color.pantryAccent)
            }

            Spacer(minLength: 0)

            Text(S.recipeMinutes(recipe.cookingTime))
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Color.pantryTextMuted)
        }
    }

    private var rescueLine: String {
        guard suggestion.rescueScore > 0, let urgent = suggestion.mostUrgentItem else { return "" }
        let count = suggestion.rescuedItems.count
        return "\(S.recipeRescues(count)) · \(S.recipeExpiresIn(urgent.name, days: urgent.daysUntilExpiry))"
    }

    private var chips: some View {
        FlowRow(spacing: 6) {
            ForEach(suggestion.matched) { chip($0, available: true) }
            ForEach(suggestion.missing) { chip($0, available: false) }
        }
    }

    private func chip(_ ingredient: RecipeIngredient, available: Bool) -> some View {
        Text(ingredient.display)
            .font(.system(size: 12, weight: .medium))
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(
                available ? Color.pantryFreshBg : Color.pantrySurfaceAlt,
                in: Capsule()
            )
            .foregroundStyle(available ? Color.pantryFresh : Color.pantryTextDim)
            .accessibilityLabel("\(ingredient.display), \(available ? S.ingredientAvailable : S.ingredientMissing)")
    }
}

/// Minimal wrapping HStack. SwiftUI has no built-in for this and the chips
/// need it in two places.
struct FlowRow: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > maxWidth, x > 0 {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: maxWidth, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX, x > bounds.minX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
