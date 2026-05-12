import SwiftUI
import SwiftData

@main
struct PantryApp: App {
    let container: ModelContainer

    init() {
        container = PantryShared.makeModelContainer()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .modelContainer(container)
        }
    }
}

enum PantryTab { case pantry, recipes }

struct RootView: View {
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @State private var selectedTab: PantryTab = .pantry
    @State private var showAddFlow = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        if !hasCompletedOnboarding {
            OnboardingView { hasCompletedOnboarding = true }
        } else {
            mainApp
        }
    }

    @ViewBuilder
    private var mainApp: some View {
        ZStack(alignment: .bottom) {
            // ── Content ──────────────────────────────────────────────────
            Group {
                switch selectedTab {
                case .pantry:
                    NavigationStack { HomeView(showAddFlow: $showAddFlow) }
                case .recipes:
                    NavigationStack { RecipesView() }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                Color.clear.frame(height: 88)
            }

            // ── Floating bar ─────────────────────────────────────────────
            GeometryReader { geo in
                let bottomPad: CGFloat  = 20
                let edgePad: CGFloat    = 20
                let fabSize: CGFloat    = 54
                let gap: CGFloat        = 12
                // Zone from right edge reserved for FAB
                let fabZoneWidth: CGFloat = fabSize + edgePad
                // Zone from left edge available for the pill (minus left padding and gap)
                let pillZoneWidth: CGFloat = geo.size.width - edgePad - gap - fabZoneWidth

                HStack(spacing: 0) {
                    // Pill — centered inside pillZone
                    HStack(spacing: 0) {
                        Spacer(minLength: 0)
                        pillBar
                        Spacer(minLength: 0)
                    }
                    .frame(width: pillZoneWidth)
                    .padding(.leading, edgePad)

                    Spacer(minLength: gap)

                    // FAB — fixed size circle
                    fabButton(size: fabSize)
                        .padding(.trailing, edgePad)
                }
                .frame(height: fabSize)
                .frame(maxWidth: .infinity, alignment: .bottom)
                .position(x: geo.size.width / 2, y: geo.size.height - bottomPad - fabSize / 2)
            }
            .frame(height: 54 + 20 + 20) // fabSize + bottomPad + top breathing room
        }
        .ignoresSafeArea(.keyboard)
        .fullScreenCover(isPresented: $showAddFlow) {
            AddFlowCoordinator { showAddFlow = false }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { checkReceiptOpenSignal() }
        }
    }

    // MARK: - Pill

    private var pillBar: some View {
        HStack(spacing: 0) {
            pillTab(.pantry,  icon: "basket.fill", label: S.pantry)
            pillTab(.recipes, icon: "fork.knife",  label: S.recipesTab)
        }
        .padding(.horizontal, 12)
        .frame(height: 54)
        .background(.regularMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5))
        .shadow(color: .black.opacity(0.12), radius: 10, y: 3)
    }

    @ViewBuilder
    private func pillTab(_ tab: PantryTab, icon: String, label: String) -> some View {
        let active = selectedTab == tab
        Button {
            guard !active else { return }
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                selectedTab = tab
            }
        } label: {
            VStack(spacing: 2) {
                Image(systemName: icon)
                    .font(.system(size: 22, weight: active ? .semibold : .regular))
                    .scaleEffect(active ? 1.06 : 1.0)
                    .animation(.spring(response: 0.28, dampingFraction: 0.65), value: active)
                Text(label)
                    .font(.system(size: 10, weight: .medium))
            }
            .foregroundStyle(active ? Color.pantryAccent : Color.secondary)
            .animation(.easeInOut(duration: 0.18), value: active)
            .frame(width: 82, height: 54)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - FAB

    private func fabButton(size: CGFloat) -> some View {
        Button { showAddFlow = true } label: {
            Image(systemName: "plus")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(Color.primary)
                .frame(width: size, height: size)
                .background(.regularMaterial, in: Circle())
                .overlay(Circle().strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5))
                .shadow(color: .black.opacity(0.12), radius: 10, y: 3)
        }
    }

    // MARK: - Helpers

    private func checkReceiptOpenSignal() {
        guard PantryShared.sharedDefaults?.bool(forKey: PantryShared.shouldOpenPantryTab) == true else { return }
        PantryShared.sharedDefaults?.removeObject(forKey: PantryShared.shouldOpenPantryTab)
        selectedTab = .pantry
    }
}
