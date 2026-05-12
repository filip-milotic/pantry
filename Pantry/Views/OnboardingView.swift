import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Container

struct OnboardingView: View {
    let onComplete: () -> Void
    @AppStorage("app_language") private var appLang = "en"
    @State private var currentPage = 0

    private var isSv: Bool { appLang == "sv" }

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.pantryBg.ignoresSafeArea()

            TabView(selection: $currentPage) {
                OBWelcomePage(isSv: isSv).tag(0)
                OBExpiryPage(isSv: isSv).tag(1)
                OBAddItemsPage(isSv: isSv).tag(2)
                OBRecipesPage(isSv: isSv).tag(3)
                OBGetStartedPage(isSv: isSv, onComplete: onComplete).tag(4)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .ignoresSafeArea()

            OBDots(current: currentPage, total: 5)
                .padding(.bottom, 36)
                .allowsHitTesting(false)
        }
        .preferredColorScheme(.light)
    }
}

// MARK: - Dots

private struct OBDots: View {
    let current: Int
    let total: Int

    var body: some View {
        HStack(spacing: 5) {
            ForEach(0..<total, id: \.self) { i in
                Capsule()
                    .fill(i == current ? Color.pantryAccent : Color.pantryText.opacity(0.15))
                    .frame(width: i == current ? 18 : 5, height: 5)
                    .animation(.spring(response: 0.38, dampingFraction: 0.72), value: current)
            }
        }
    }
}

// MARK: - Animation helper

private extension View {
    func obFadeUp(_ appeared: Bool, delay: Double, yOffset: CGFloat = 14) -> some View {
        self
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared ? 0 : yOffset)
            .animation(.spring(response: 0.46, dampingFraction: 0.82).delay(delay), value: appeared)
    }
}

// MARK: - Screen 1: Welcome

private struct OBWelcomePage: View {
    let isSv: Bool
    @State private var appeared = false

    private var appIcon: UIImage? {
        if let icons = Bundle.main.infoDictionary?["CFBundleIcons"] as? [String: Any],
           let primary = icons["CFBundlePrimaryIcon"] as? [String: Any],
           let files = primary["CFBundleIconFiles"] as? [String],
           let name = files.last {
            return UIImage(named: name)
        }
        return UIImage(named: "AppIcon")
    }

    var body: some View {
        VStack(spacing: 0) {
            Spacer()

            Group {
                if let icon = appIcon {
                    Image(uiImage: icon)
                        .resizable()
                        .frame(width: 88, height: 88)
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                } else {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(Color.pantryAccentBg)
                        .frame(width: 88, height: 88)
                }
            }
            .shadow(color: .black.opacity(0.15), radius: 16, x: 0, y: 6)
            .opacity(appeared ? 1 : 0)
            .scaleEffect(appeared ? 1 : 0.72)
            .offset(y: appeared ? 0 : 10)
            .animation(.spring(response: 0.52, dampingFraction: 0.78).delay(0.06), value: appeared)
            .padding(.bottom, 22)

            Text("Pantry")
                .font(.system(size: 46, weight: .heavy))
                .tracking(-2)
                .foregroundStyle(Color.pantryText)
                .obFadeUp(appeared, delay: 0.18, yOffset: 16)
                .padding(.bottom, 10)

            Text(isSv ? "Låt aldrig mat gå ur datum igen." : "Never let food go out of date again.")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(Color.pantryTextMuted)
                .multilineTextAlignment(.center)
                .obFadeUp(appeared, delay: 0.30, yOffset: 12)

            Spacer()
            Spacer()
        }
        .padding(.horizontal, 32)
        .onAppear { appeared = true }
    }
}

// MARK: - Screen 2: Expiry tracking

private struct OBExpiryRow: View {
    let name: String
    let category: String
    let label: String
    let barColor: Color
    let pillColor: Color
    let pillBg: Color
    let index: Int
    let appeared: Bool

    private var rowDelay:  Double { 0.21 + Double(index) * 0.08 }
    private var barDelay:  Double { rowDelay + 0.09 }
    private var pillDelay: Double { rowDelay + 0.15 }

    var body: some View {
        HStack(spacing: 14) {
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(barColor)
                .frame(width: 4)
                .scaleEffect(y: appeared ? 1 : 0, anchor: .bottom)
                .animation(.spring(response: 0.36, dampingFraction: 0.80).delay(barDelay), value: appeared)

            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Color.pantryText)
                Text(category)
                    .font(.system(size: 11))
                    .foregroundStyle(Color.pantryTextDim)
            }

            Spacer()

            Text(label)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(pillColor)
                .padding(.horizontal, 12)
                .padding(.vertical, 4)
                .background(pillBg, in: Capsule())
                .opacity(appeared ? 1 : 0)
                .scaleEffect(appeared ? 1 : 0.8)
                .animation(.spring(response: 0.30, dampingFraction: 0.78).delay(pillDelay), value: appeared)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .background(Color.pantrySurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .opacity(appeared ? 1 : 0)
        .offset(y: appeared ? 0 : 20)
        .animation(.spring(response: 0.40, dampingFraction: 0.80).delay(rowDelay), value: appeared)
    }
}

private struct OBExpiryPage: View {
    let isSv: Bool
    @State private var appeared = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Pantry")
                .font(.system(size: 10, weight: .heavy))
                .tracking(3)
                .textCase(.uppercase)
                .foregroundStyle(Color.pantryAccent)
                .obFadeUp(appeared, delay: 0.04, yOffset: 10)
                .padding(.bottom, 8)

            Text(isSv ? "Få stenkoll på vad du har i kylen" : "Always know what's expiring")
                .font(.system(size: 22, weight: .heavy))
                .tracking(-0.7)
                .foregroundStyle(Color.pantryText)
                .obFadeUp(appeared, delay: 0.13)
                .padding(.bottom, 18)

            VStack(spacing: 8) {
                OBExpiryRow(
                    name: isSv ? "Jordgubbar" : "Strawberries",
                    category: isSv ? "Bär" : "Berries",
                    label: isSv ? "Idag" : "Today",
                    barColor: .pantryExpired, pillColor: .pantryExpired, pillBg: .pantryExpiredBg,
                    index: 0, appeared: appeared
                )
                OBExpiryRow(
                    name: isSv ? "Mjölk" : "Milk",
                    category: isSv ? "Mejeri" : "Dairy",
                    label: isSv ? "2 dagar" : "2 days",
                    barColor: .pantryExpiring, pillColor: .pantryExpiring, pillBg: .pantryExpiringBg,
                    index: 1, appeared: appeared
                )
                OBExpiryRow(
                    name: isSv ? "Cheddar" : "Cheddar",
                    category: isSv ? "Mejeri – ost" : "Cheese",
                    label: isSv ? "5 dagar" : "5 days",
                    barColor: .pantrySoon, pillColor: .pantrySoon, pillBg: .pantrySoonBg,
                    index: 2, appeared: appeared
                )
                OBExpiryRow(
                    name: isSv ? "Äpplen" : "Apples",
                    category: isSv ? "Annan frukt" : "Fruit",
                    label: isSv ? "8 dagar" : "8 days",
                    barColor: .pantryFresh, pillColor: .pantryFresh, pillBg: .pantryFreshBg,
                    index: 3, appeared: appeared
                )
            }

            Text(isSv
                 ? "Varor färgkodas efter utgångsdatum — från grönt till rött."
                 : "Items are colour-coded by expiry date — green to red.")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Color.pantryTextMuted)
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.pantryAccentBg, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .obFadeUp(appeared, delay: 0.62, yOffset: 10)
                .padding(.top, 14)

            Spacer()
        }
        .padding(.horizontal, 22)
        .padding(.top, 52)
        .padding(.bottom, 72)
        .onAppear { appeared = true }
    }
}

// MARK: - Screen 3: Add items

private struct OBMethodCard: View {
    let title: String
    let subtitle: String
    let tag: String
    let icon: String
    let accentColor: Color
    let accentBg: Color
    let index: Int
    let appeared: Bool

    private var cardDelay: Double { 0.21 + Double(index) * 0.11 }
    private var iconDelay: Double { cardDelay + 0.11 }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Image(systemName: icon)
                .font(.system(size: 22, weight: .medium))
                .foregroundStyle(accentColor)
                .frame(width: 48, height: 48)
                .background(accentBg, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(accentColor.opacity(0.20), lineWidth: 1)
                )
                .opacity(appeared ? 1 : 0)
                .scaleEffect(appeared ? 1 : 0.6)
                .animation(.spring(response: 0.40, dampingFraction: 0.78).delay(iconDelay), value: appeared)
                .padding(.bottom, 12)

            Text(title)
                .font(.system(size: 16, weight: .heavy))
                .tracking(-0.3)
                .foregroundStyle(Color.pantryText)
                .padding(.bottom, 5)

            Text(subtitle)
                .font(.system(size: 12))
                .foregroundStyle(Color.pantryTextMuted)
                .lineSpacing(3)

            Spacer()

            Text(tag)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(accentColor)
                .padding(.horizontal, 11)
                .padding(.vertical, 4)
                .background(accentBg, in: Capsule())
                .padding(.top, 12)
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(Color.pantrySurface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .opacity(appeared ? 1 : 0)
        .offset(y: appeared ? 0 : 28)
        .scaleEffect(appeared ? 1 : 0.97)
        .animation(.spring(response: 0.46, dampingFraction: 0.80).delay(cardDelay), value: appeared)
    }
}

private struct OBAddItemsPage: View {
    let isSv: Bool
    @State private var appeared = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(isSv ? "Lägg till varor" : "Add items")
                .font(.system(size: 10, weight: .heavy))
                .tracking(3)
                .textCase(.uppercase)
                .foregroundStyle(Color.pantryFrozen)
                .obFadeUp(appeared, delay: 0.04, yOffset: 10)
                .padding(.bottom, 8)

            Text(isSv ? "Två enkla sätt att komma igång" : "Two simple ways to get started")
                .font(.system(size: 22, weight: .heavy))
                .tracking(-0.7)
                .foregroundStyle(Color.pantryText)
                .obFadeUp(appeared, delay: 0.13)
                .padding(.bottom, 18)

            VStack(spacing: 10) {
                OBMethodCard(
                    title: isSv ? "Skanna en vara" : "Scan an item",
                    subtitle: isSv
                        ? "Lägg till varor en i taget och ange utgångsdatum direkt med kameran."
                        : "Add items one at a time and enter the expiry date with your camera.",
                    tag: isSv ? "En vara i taget" : "One item at a time",
                    icon: "camera.viewfinder",
                    accentColor: Color.pantryAccent,
                    accentBg: Color.pantryAccentBg,
                    index: 0, appeared: appeared
                )
                OBMethodCard(
                    title: isSv ? "Importera kvitto" : "Import a receipt",
                    subtitle: isSv
                        ? "Dela ett PDF-kvitto från Kivra eller annan app — alla varor läggs till automatiskt."
                        : "Share a PDF receipt from Kivra or any app — all items are added at once.",
                    tag: isSv ? "Från Kivra & andra appar" : "From Kivra & other apps",
                    icon: "doc.text",
                    accentColor: Color.pantryFrozen,
                    accentBg: Color.pantryFrozenBg,
                    index: 1, appeared: appeared
                )
            }
            .frame(maxHeight: .infinity)

            Text(isSv ? "Välj det som passar — du kan använda båda." : "Use whichever works — or both.")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Color.pantryTextDim)
                .frame(maxWidth: .infinity, alignment: .center)
                .opacity(appeared ? 1 : 0)
                .animation(.easeInOut(duration: 0.28).delay(0.51), value: appeared)
                .padding(.top, 14)
        }
        .padding(.horizontal, 22)
        .padding(.top, 52)
        .padding(.bottom, 72)
        .onAppear { appeared = true }
    }
}

// MARK: - Screen 4: Recipes

private struct OBChip: View {
    let text: String
    let have: Bool
    let index: Int
    let appeared: Bool

    var body: some View {
        Text(text)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(have ? Color.pantryFresh : Color.pantryTextMuted)
            .padding(.horizontal, 13)
            .padding(.vertical, 5)
            .background(
                have ? Color.pantryFreshBg : Color.pantryText.opacity(0.06),
                in: Capsule()
            )
            .overlay(
                Capsule().strokeBorder(
                    have ? Color.pantryFresh.opacity(0.22) : Color.pantryText.opacity(0.10),
                    lineWidth: 1
                )
            )
            .opacity(appeared ? 1 : 0)
            .scaleEffect(appeared ? 1 : 0.75)
            .offset(y: appeared ? 0 : 6)
            .animation(.spring(response: 0.32, dampingFraction: 0.78).delay(0.39 + Double(index) * 0.065), value: appeared)
    }
}

private struct OBRecipesPage: View {
    let isSv: Bool
    @State private var appeared = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(isSv ? "Recept" : "Recipes")
                .font(.system(size: 10, weight: .heavy))
                .tracking(3)
                .textCase(.uppercase)
                .foregroundStyle(Color.pantryFresh)
                .obFadeUp(appeared, delay: 0.04, yOffset: 10)
                .padding(.bottom, 8)

            Text(isSv ? "Recept utifrån vad du har hemma" : "Recipes based on what you have")
                .font(.system(size: 22, weight: .heavy))
                .tracking(-0.7)
                .foregroundStyle(Color.pantryText)
                .obFadeUp(appeared, delay: 0.13)
                .padding(.bottom, 18)

            VStack(alignment: .leading, spacing: 0) {
                // Recipe card header
                VStack(alignment: .leading, spacing: 4) {
                    Text(isSv ? "Jordgubbssmoothie" : "Strawberry Smoothie")
                        .font(.system(size: 18, weight: .heavy))
                        .tracking(-0.4)
                        .foregroundStyle(Color.pantryText)
                    Text(isSv ? "Förslag baserat på varor som snart går ut" : "Suggested based on items expiring soon")
                        .font(.system(size: 12))
                        .foregroundStyle(Color.pantryTextDim)
                }
                .padding(.horizontal, 18)
                .padding(.top, 16)
                .padding(.bottom, 13)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    LinearGradient(
                        colors: [Color.pantryFreshBg, Color.pantryAccentBg.opacity(0.5)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    ),
                    in: UnevenRoundedRectangle(
                        topLeadingRadius: 22, bottomLeadingRadius: 0,
                        bottomTrailingRadius: 0, topTrailingRadius: 22,
                        style: .continuous
                    )
                )

                Divider().overlay(Color.pantrySep)

                // Ingredients
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 7) {
                        Text(isSv ? "Du har" : "You have")
                            .font(.system(size: 10, weight: .bold))
                            .tracking(1)
                            .textCase(.uppercase)
                            .foregroundStyle(Color.pantryTextDim)

                        FlowLayout(spacing: 6) {
                            OBChip(text: isSv ? "Jordgubbar" : "Strawberries", have: true,  index: 0, appeared: appeared)
                            OBChip(text: isSv ? "Mjölk" : "Milk",             have: true,  index: 1, appeared: appeared)
                            OBChip(text: isSv ? "Honung" : "Honey",           have: true,  index: 2, appeared: appeared)
                        }
                    }

                    VStack(alignment: .leading, spacing: 7) {
                        Text(isSv ? "Du saknar" : "You need")
                            .font(.system(size: 10, weight: .bold))
                            .tracking(1)
                            .textCase(.uppercase)
                            .foregroundStyle(Color.pantryTextDim)

                        FlowLayout(spacing: 6) {
                            OBChip(text: isSv ? "Banan" : "Banana",  have: false, index: 3, appeared: appeared)
                            OBChip(text: isSv ? "Vanilj" : "Vanilla", have: false, index: 4, appeared: appeared)
                        }
                    }
                }
                .padding(18)
            }
            .background(Color.pantrySurface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared ? 0 : 22)
            .scaleEffect(appeared ? 1 : 0.97)
            .animation(.spring(response: 0.46, dampingFraction: 0.80).delay(0.22), value: appeared)

            Text(isSv
                 ? "Pantry föreslår recept baserat på varor som snart löper ut — så ingenting behöver slängas."
                 : "Pantry suggests recipes based on items expiring soon — so nothing goes to waste.")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Color.pantryTextMuted)
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.pantryFreshBg, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .obFadeUp(appeared, delay: 0.72, yOffset: 10)
                .padding(.top, 14)

            Spacer()
        }
        .padding(.horizontal, 22)
        .padding(.top, 52)
        .padding(.bottom, 72)
        .onAppear { appeared = true }
    }
}

// MARK: - Screen 5: Get started

private struct OBGetStartedPage: View {
    let isSv: Bool
    let onComplete: () -> Void
    @State private var appeared = false
    @State private var checkProgress: CGFloat = 0

    var body: some View {
        ZStack {
            // Ambient glow
            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color.pantryAccent.opacity(0.09), .clear],
                        center: .center, startRadius: 0, endRadius: 130
                    )
                )
                .frame(width: 260, height: 260)
                .offset(y: -120)
                .opacity(appeared ? 1 : 0)
                .animation(.easeInOut(duration: 0.6).delay(0.06), value: appeared)

            VStack(spacing: 0) {
                Spacer()

                // Check circle
                ZStack {
                    Circle()
                        .fill(Color.pantryFreshBg)
                    Circle()
                        .strokeBorder(Color.pantryFresh.opacity(0.28), lineWidth: 2)

                    // Animated checkmark path
                    CheckmarkShape()
                        .trim(from: 0, to: checkProgress)
                        .stroke(Color.pantryFresh, style: StrokeStyle(lineWidth: 2.6, lineCap: .round, lineJoin: .round))
                        .frame(width: 34, height: 34)
                }
                .frame(width: 68, height: 68)
                .opacity(appeared ? 1 : 0)
                .scaleEffect(appeared ? 1 : 0.5)
                .animation(.spring(response: 0.50, dampingFraction: 0.78).delay(0.14), value: appeared)
                .padding(.bottom, 20)

                Text(isSv ? "Allt klart." : "You're all set.")
                    .font(.system(size: 34, weight: .heavy))
                    .tracking(-1.4)
                    .foregroundStyle(Color.pantryText)
                    .obFadeUp(appeared, delay: 0.54, yOffset: 16)
                    .padding(.bottom, 8)

                Text(isSv
                     ? "Börja lägga till varor och håll koll på vad du har hemma."
                     : "Start adding items and keep track of what you have at home.")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Color.pantryTextMuted)
                    .multilineTextAlignment(.center)
                    .obFadeUp(appeared, delay: 0.65, yOffset: 12)
                    .padding(.horizontal, 8)
                    .padding(.bottom, 36)

                Button(action: onComplete) {
                    Text(isSv ? "Kom igång" : "Get started")
                        .font(.system(size: 17, weight: .bold))
                        .tracking(-0.3)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 18)
                        .background(Color.pantryAccent, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .buttonStyle(.plain)
                .opacity(appeared ? 1 : 0)
                .offset(y: appeared ? 0 : 12)
                .scaleEffect(appeared ? 1 : 0.96)
                .animation(.spring(response: 0.46, dampingFraction: 0.80).delay(0.76), value: appeared)

                Spacer().frame(height: 72)
            }
            .padding(.horizontal, 28)
        }
        .onAppear {
            appeared = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.36) {
                withAnimation(.spring(response: 0.44, dampingFraction: 0.80)) {
                    checkProgress = 1
                }
            }
        }
    }
}

// MARK: - Checkmark shape

private struct CheckmarkShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to:   CGPoint(x: rect.minX + rect.width * 0.18, y: rect.midY))
        p.addLine(to: CGPoint(x: rect.midX - rect.width * 0.06, y: rect.maxY - rect.height * 0.22))
        p.addLine(to: CGPoint(x: rect.maxX - rect.width * 0.12, y: rect.minY + rect.height * 0.18))
        return p
    }
}

// MARK: - Flow layout (wrapping chip rows)

private struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        let width = proposal.width ?? 0
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowH: CGFloat = 0

        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x + size.width > width, x > 0 {
                y += rowH + spacing
                x = 0; rowH = 0
            }
            x += size.width + spacing
            rowH = max(rowH, size.height)
        }
        return CGSize(width: width, height: y + rowH)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        var x = bounds.minX
        var y = bounds.minY
        var rowH: CGFloat = 0

        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX, x > bounds.minX {
                y += rowH + spacing
                x = bounds.minX; rowH = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowH = max(rowH, size.height)
        }
    }
}
