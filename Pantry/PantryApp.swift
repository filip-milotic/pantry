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

// MARK: - Tab enum

enum PantryTab { case pantry, recipes }

// MARK: - Root view

struct RootView: View {
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @State private var selectedTab: PantryTab = .pantry
    @State private var showAddFlow = false
    @Environment(\.scenePhase) private var scenePhase

    private let barHeight: CGFloat = 54
    private let barBottomPad: CGFloat = 16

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
            // Tab content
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
                Color.clear.frame(height: barHeight + barBottomPad + 8)
            }

            // Floating bar
            floatingBar
        }
        .fullScreenCover(isPresented: $showAddFlow) {
            AddFlowCoordinator { showAddFlow = false }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { checkReceiptOpenSignal() }
        }
    }

    // MARK: - Floating bar

    private var floatingBar: some View {
        GeometryReader { geo in
            let edgePad: CGFloat  = 20
            let fabWidth: CGFloat = barHeight
            let gap: CGFloat      = 12
            let fabZone: CGFloat  = fabWidth + edgePad + gap
            let pillZone: CGFloat = geo.size.width - edgePad - fabZone

            HStack(spacing: 0) {
                HStack(spacing: 0) {
                    Spacer(minLength: 0)
                    tabPill
                    Spacer(minLength: 0)
                }
                .frame(width: pillZone)
                .padding(.leading, edgePad)

                HStack(spacing: 0) {
                    Spacer(minLength: gap)
                    fabButton
                    Spacer(minLength: edgePad)
                }
                .frame(width: fabZone)
            }
            .frame(height: barHeight)
        }
        .frame(height: barHeight)
        .padding(.bottom, barBottomPad)
    }

    // MARK: - Tab pill

    private var tabPill: some View {
        HStack(spacing: 0) {
            tabButton(.pantry,  icon: "refrigerator.fill", label: S.pantry)
            tabButton(.recipes, icon: "fork.knife",        label: S.recipesTab)
        }
        .padding(.horizontal, 12)
        .frame(height: barHeight)
        .background(.regularMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5))
        .shadow(color: .black.opacity(0.12), radius: 10, y: 3)
    }

    @ViewBuilder
    private func tabButton(_ tab: PantryTab, icon: String, label: String) -> some View {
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
            .foregroundStyle(active ? Color.accentColor : Color.secondary)
            .animation(.easeInOut(duration: 0.2), value: active)
            .frame(width: 82)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - FAB

    private var fabButton: some View {
        Button { showAddFlow = true } label: {
            Image(systemName: "plus")
                .font(.system(size: 20, weight: .semibold))
                .frame(width: barHeight, height: barHeight)
                .foregroundStyle(.primary)
                .background(.regularMaterial, in: Circle())
                .overlay(Circle().strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5))
                .shadow(color: .black.opacity(0.15), radius: 14, y: 4)
        }
    }

    // MARK: - Helpers

    private func checkReceiptOpenSignal() {
        guard PantryShared.sharedDefaults?.bool(forKey: PantryShared.shouldOpenPantryTab) == true else { return }
        PantryShared.sharedDefaults?.removeObject(forKey: PantryShared.shouldOpenPantryTab)
        selectedTab = .pantry
    }
}
