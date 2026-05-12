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
        ZStack {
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

            // ── Floating tab bar ─────────────────────────────────────────
            CustomTabBar(selectedTab: $selectedTab, onAddTap: { showAddFlow = true })
        }
        .ignoresSafeArea(.keyboard)
        .fullScreenCover(isPresented: $showAddFlow) {
            AddFlowCoordinator { showAddFlow = false }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { checkReceiptOpenSignal() }
        }
    }

    // MARK: - Helpers

    private func checkReceiptOpenSignal() {
        guard PantryShared.sharedDefaults?.bool(forKey: PantryShared.shouldOpenPantryTab) == true else { return }
        PantryShared.sharedDefaults?.removeObject(forKey: PantryShared.shouldOpenPantryTab)
        selectedTab = .pantry
    }
}
