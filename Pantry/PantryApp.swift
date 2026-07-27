import SwiftUI
import SwiftData

@main
struct PantryApp: App {
    let container: ModelContainer

    init() {
        AICredentials.migrateFromDefaultsIfNeeded()
        container = PantryShared.makeModelContainer()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .modelContainer(container)
        }
    }
}

enum PantryTab: CaseIterable {
    case pantry, recipes, shoppingList, statistics

    var icon: String {
        switch self {
        case .pantry:       return "basket.fill"
        case .recipes:      return "fork.knife"
        case .shoppingList: return "cart.fill"
        case .statistics:   return "chart.bar.fill"
        }
    }

    var label: String {
        switch self {
        case .pantry:       return S.pantry
        case .recipes:      return S.recipesTab
        case .shoppingList: return S.shoppingList
        case .statistics:   return S.statistics
        }
    }
}

struct RootView: View {
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @State private var selectedTab: PantryTab = .pantry
    @State private var showAddFlow = false
    @State private var showSettings = false
    @State private var showCleanup = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.modelContext) private var modelContext

    @Query(filter: #Predicate<PantryItem> { $0.needsDateTriage == false })
    private var allItems: [PantryItem]

    private var cleanupItems: [PantryItem] {
        allItems.filter { !$0.isFrozen }
    }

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
                case .shoppingList:
                    NavigationStack { ShoppingListView() }
                case .statistics:
                    NavigationStack { StatisticsView() }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            // Reserve room for the floating bar so every tab root can scroll its
            // last row clear of it. Applied once here rather than per-view, which
            // is how three of the four tabs ended up without it.
            .safeAreaInset(edge: .bottom) {
                Color.clear.frame(height: BottomBar.contentClearance)
            }

            // ── Floating tab bar ─────────────────────────────────────────
            BottomBar(
                selectedTab: $selectedTab,
                onAddTap: { showAddFlow = true },
                onAction: { action in
                    switch action {
                    case .cleanup:  showCleanup = true
                    case .settings: showSettings = true
                    }
                }
            )
        }
        .ignoresSafeArea(.keyboard)
        .fullScreenCover(isPresented: $showAddFlow) {
            AddFlowCoordinator()
        }
        .sheet(isPresented: $showSettings) {
            SettingsView()
        }
        .fullScreenCover(isPresented: $showCleanup) {
            CleanupView(items: cleanupItems)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { checkReceiptOpenSignal() }
        }
        // Adopts pre-V4 shopping items into a default list. Idempotent, and runs
        // here so it happens even if the shopping tab is never opened.
        .task { ShoppingList.ensureDefaultList(in: modelContext) }
    }

    // MARK: - Helpers

    private func checkReceiptOpenSignal() {
        guard PantryShared.sharedDefaults?.bool(forKey: PantryShared.shouldOpenPantryTab) == true else { return }
        PantryShared.sharedDefaults?.removeObject(forKey: PantryShared.shouldOpenPantryTab)
        selectedTab = .pantry
    }
}
