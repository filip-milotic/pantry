import SwiftUI

// MARK: - Modal actions

/// Menu entries that are not tabs. Kept separate from `PantryTab` so
/// "switch to the settings tab" is not expressible.
enum NavMenuAction: CaseIterable {
    case cleanup, settings

    var icon: String {
        switch self {
        case .cleanup:  return "sparkles"
        case .settings: return "gearshape.fill"
        }
    }

    var label: String {
        switch self {
        case .cleanup:  return S.cleanup
        case .settings: return S.settingsTitle
        }
    }
}

// MARK: - One menu row

struct NavMenuPill: View {
    let icon: String
    let label: String
    let isActive: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .medium))
                    .frame(width: 22)
                Text(label)
                    .font(.system(size: 15, weight: isActive ? .semibold : .medium))
                    .lineLimit(1)
            }
            .foregroundStyle(isActive ? Color.pantryOnAccent : Color.primary.opacity(0.92))
            .padding(.horizontal, 16)
            .frame(height: 44)
            .background {
                if isActive {
                    Capsule().fill(Color.pantryAccent)
                } else {
                    Capsule()
                        .fill(.ultraThinMaterial)
                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.34), lineWidth: 1))
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isActive ? [.isSelected] : [])
    }
}

// MARK: - Left button and its expansion

struct NavMenuButton: View {
    @Binding var selectedTab: PantryTab
    @Binding var isOpen: Bool
    let onAction: (NavMenuAction) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Shorter than the 64pt `+` circle, so the action stays the largest thing
    /// on screen without touching it.
    private let capsuleHeight: CGFloat = 56

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if isOpen {
                ForEach(Array(PantryTab.allCases.enumerated()), id: \.element) { index, tab in
                    NavMenuPill(
                        icon: tab.icon,
                        label: tab.label,
                        isActive: tab == selectedTab
                    ) {
                        close()
                        selectedTab = tab
                    }
                    .transition(transition)
                    .animation(motion.delay(delay(for: index)), value: isOpen)
                }

                Divider()
                    .frame(width: 132)
                    .padding(.vertical, 2)
                    .transition(.opacity)

                ForEach(Array(NavMenuAction.allCases.enumerated()), id: \.element) { index, action in
                    NavMenuPill(
                        icon: action.icon,
                        label: action.label,
                        isActive: false
                    ) {
                        close()
                        onAction(action)
                    }
                    .transition(transition)
                    .animation(motion.delay(delay(for: PantryTab.allCases.count + index)), value: isOpen)
                }
            }

            toggleButton
        }
    }

    // MARK: Toggle

    /// A glass capsule, deliberately unlike the amber `+` circle: different
    /// silhouette, lighter weight, and wider. That asymmetry is what keeps
    /// navigation from competing with the primary action.
    ///
    /// It is also the same primitive as the pills it expands into, so the open
    /// state is a pill multiplying rather than a circle morphing.
    private var toggleButton: some View {
        Button {
            UISelectionFeedbackGenerator().selectionChanged()
            withAnimation(motion) { isOpen.toggle() }
        } label: {
            HStack(spacing: 9) {
                Image(systemName: isOpen ? "xmark" : selectedTab.icon)
                    .font(.system(size: 21, weight: .semibold))
                    .foregroundStyle(Color.pantryAccent)
                    .contentTransition(.symbolEffect(.replace))
                    .frame(width: 24)

                // The label stays put in both states so the capsule keeps its
                // width and nothing jumps as the menu opens.
                Text(selectedTab.label)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Color.pantryText)
                    .lineLimit(1)

                Image(systemName: isOpen ? "chevron.down" : "chevron.up")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.pantryTextMuted)
                    .contentTransition(.symbolEffect(.replace))
            }
            .padding(.leading, 15)
            .padding(.trailing, 18)
            .frame(height: capsuleHeight)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .glassCapsuleBackground()
        .accessibilityLabel(isOpen ? S.navMenuCollapse : S.navMenuExpand(selectedTab.label))
    }

    // MARK: Motion

    private var motion: Animation {
        reduceMotion ? .easeInOut(duration: 0.18) : .spring(response: 0.34, dampingFraction: 0.8)
    }

    private var transition: AnyTransition {
        reduceMotion
            ? .opacity
            : .move(edge: .bottom).combined(with: .opacity)
    }

    private func delay(for index: Int) -> Double {
        guard !reduceMotion, isOpen else { return 0 }
        return Double(index) * 0.04
    }

    private func close() {
        withAnimation(motion) { isOpen = false }
    }
}

// MARK: - Bar layout

struct BottomBar: View {
    @Binding var selectedTab: PantryTab
    let onAddTap: () -> Void
    let onAction: (NavMenuAction) -> Void

    @State private var isMenuOpen = false

    /// Vertical room a tab root must reserve so its last row isn't hidden behind
    /// the bar. Lives here because this is the only type that knows the bar's
    /// geometry; callers shouldn't be restating it.
    ///
    /// Deliberately a fixed reservation rather than `safeAreaBar`: this bar grows
    /// when the menu opens, and `safeAreaBar` would inset by the expanded height,
    /// reflowing all the content on every tap.
    static let contentClearance: CGFloat = 72

    private let diameter: CGFloat = 64

    // Concentric corner insets: for a shape of radius r sitting in a screen
    // corner of radius R, the gap reads even when the inset is R - r. The screen
    // corner is ~55pt, so the flatter capsule (r=28) needs more room than the
    // rounder FAB (r=32). Equal insets are what made the capsule look pinched.
    private let capsuleInset: CGFloat = 27
    private let fabInset: CGFloat = 23

    /// On top of the safe area, which already clears the home indicator.
    private let bottomInset: CGFloat = 8

    var body: some View {
        ZStack(alignment: .bottom) {
            if isMenuOpen {
                Color.black.opacity(0.2)
                    .ignoresSafeArea()
                    .transition(.opacity)
                    .onTapGesture {
                        withAnimation(.spring(response: 0.34, dampingFraction: 0.8)) {
                            isMenuOpen = false
                        }
                    }
                    .accessibilityLabel(S.navMenuCollapse)
            }

            // Deliberately does NOT ignore the safe area. The previous version
            // read geo.safeAreaInsets inside an .ignoresSafeArea() GeometryReader,
            // where those insets evaluate to zero — so the bar sat 20pt off the
            // physical bottom, on top of the home indicator, instead of clearing
            // it. Staying inside the safe area gets that for free.
            HStack(alignment: .bottom) {
                NavMenuButton(
                    selectedTab: $selectedTab,
                    isOpen: $isMenuOpen,
                    onAction: onAction
                )
                .padding(.leading, capsuleInset)

                Spacer(minLength: 0)

                addButton
                    .padding(.trailing, fabInset)
            }
            .padding(.bottom, bottomInset)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        }
    }

    private var addButton: some View {
        Button(action: onAddTap) {
            Image(systemName: "plus")
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(Color.pantryOnAccent)
                .frame(width: diameter, height: diameter)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accentGlassCircleBackground()
        .accessibilityLabel(S.addItem)
    }
}

// MARK: - Glass treatment

private extension View {
    /// Matches the material, hairline and shadow of HomeView's header pill and
    /// the menu pills, so the closed button reads as part of the same family.
    func glassCapsuleBackground() -> some View {
        background {
            Capsule()
                .fill(.ultraThinMaterial)
                .overlay {
                    Capsule().strokeBorder(Color.white.opacity(0.30), lineWidth: 1)
                }
                .shadow(color: .black.opacity(0.10), radius: 14, y: 5)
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
