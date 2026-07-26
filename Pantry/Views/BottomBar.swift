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

    private let diameter: CGFloat = 64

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

    private var toggleButton: some View {
        Button {
            UISelectionFeedbackGenerator().selectionChanged()
            withAnimation(motion) { isOpen.toggle() }
        } label: {
            Image(systemName: isOpen ? "xmark" : selectedTab.icon)
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(Color.pantryOnAccent)
                .contentTransition(.symbolEffect(.replace))
                .frame(width: diameter, height: diameter)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accentGlassCircleBackground()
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

    private let diameter: CGFloat = 64
    private let outerPadding: CGFloat = 20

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

            GeometryReader { geo in
                HStack(alignment: .bottom) {
                    NavMenuButton(
                        selectedTab: $selectedTab,
                        isOpen: $isMenuOpen,
                        onAction: onAction
                    )
                    Spacer(minLength: 0)
                    addButton
                }
                .padding(.horizontal, outerPadding)
                .padding(.bottom, geo.safeAreaInsets.bottom + outerPadding)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            }
            .ignoresSafeArea()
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
