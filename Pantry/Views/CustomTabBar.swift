import SwiftUI

struct CustomTabBar: View {
    @Binding var selectedTab: PantryTab
    var onAddTap: () -> Void

    @Namespace private var tabSelectionNamespace

    private let barHeight: CGFloat = 64
    private let tabWidth: CGFloat = 96
    private let tabInset: CGFloat = 5
    private let elementSpacing: CGFloat = 14
    private let outerPadding: CGFloat = 20

    var body: some View {
        GeometryReader { geo in
            HStack(alignment: .center, spacing: elementSpacing) {
                leftPill
                Spacer()
                addButton
            }
            .padding(.horizontal, outerPadding)
            .padding(.bottom, geo.safeAreaInsets.bottom + outerPadding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        }
        .ignoresSafeArea()
    }

    // MARK: - Left pill (two tabs, shared capsule)

    private var leftPill: some View {
        HStack(spacing: 0) {
            tabItem(.pantry,  icon: "basket.fill", label: S.pantry)
            tabItem(.recipes, icon: "fork.knife",  label: S.recipesTab)
        }
        .padding(tabInset)
        .frame(height: barHeight)
        .glassCapsuleBackground()
    }

    private func tabItem(_ tab: PantryTab, icon: String, label: String) -> some View {
        let active = selectedTab == tab
        return Button {
            guard !active else { return }
            withAnimation(.spring(response: 0.46, dampingFraction: 0.78)) {
                selectedTab = tab
            }
        } label: {
            VStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.system(size: 23, weight: active ? .semibold : .medium))
                    .frame(height: 27)
                    .scaleEffect(active ? 1.04 : 1.0)
                    .symbolEffect(.bounce, value: active)
                    .animation(.spring(response: 0.46, dampingFraction: 0.78), value: active)
                Text(label)
                    .font(.system(size: 12, weight: active ? .semibold : .medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .foregroundStyle(active ? Color(red: 0, green: 0.478, blue: 1) : Color.primary.opacity(0.92))
            .frame(width: tabWidth, height: barHeight - (tabInset * 2))
            .background {
                if active {
                    Capsule()
                        .fill(.thinMaterial)
                        .matchedGeometryEffect(id: "activeTab", in: tabSelectionNamespace)
                        .overlay {
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [
                                            Color.white.opacity(0.56),
                                            Color.white.opacity(0.24),
                                            Color.white.opacity(0.10)
                                        ],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                        }
                        .overlay {
                            Capsule()
                                .strokeBorder(Color.white.opacity(0.42), lineWidth: 1)
                        }
                        .shadow(color: .white.opacity(0.35), radius: 8, x: -4, y: -4)
                        .shadow(color: .black.opacity(0.10), radius: 12, x: 6, y: 8)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Add button

    private var addButton: some View {
        Button(action: onAddTap) {
            Image(systemName: "plus")
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(Color.pantryOnAccent)
                .frame(width: barHeight, height: barHeight)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accentGlassCircleBackground()
    }
}

private extension View {
    func glassCapsuleBackground() -> some View {
        background {
            Capsule()
                .fill(.ultraThinMaterial)
                .overlay {
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.38),
                                    Color.white.opacity(0.16),
                                    Color.white.opacity(0.05)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                }
                .overlay {
                    Capsule()
                        .strokeBorder(Color.white.opacity(0.34), lineWidth: 1)
                }
                .shadow(color: .white.opacity(0.28), radius: 12, x: -6, y: -6)
                .shadow(color: .black.opacity(0.12), radius: 18, x: 0, y: 10)
        }
    }

    func accentGlassCircleBackground() -> some View {
        background {
            Circle()
                .fill(Color.pantryAccent)
                .overlay {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.34),
                                    Color.pantryAccentSoft.opacity(0.18),
                                    Color.black.opacity(0.08)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                }
                .overlay {
                    Circle()
                        .strokeBorder(Color.white.opacity(0.42), lineWidth: 1)
                }
                .shadow(color: Color.pantryAccent.opacity(0.28), radius: 10, x: 0, y: 5)
                .shadow(color: .black.opacity(0.12), radius: 12, x: 0, y: 7)
        }
    }
}
