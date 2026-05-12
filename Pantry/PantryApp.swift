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

struct RootView: View {
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @State private var selectedTab = 0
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
        TabView(selection: $selectedTab) {
            NavigationStack {
                HomeView(showAddFlow: $showAddFlow)
            }
            .tabItem { Label(S.pantry, systemImage: "basket.fill") }
            .tag(0)

            NavigationStack {
                RecipesView()
            }
            .tabItem { Label(S.recipesTab, systemImage: "fork.knife") }
            .tag(1)

            Color.clear
                .tabItem { Label("", systemImage: "plus") }
                .tag(2)
        }
        .tint(Color.pantryAccent)
        .fullScreenCover(isPresented: $showAddFlow) {
            AddFlowCoordinator { showAddFlow = false }
        }
        .onChange(of: selectedTab) { _, tab in
            if tab == 2 { selectedTab = 0; showAddFlow = true }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { checkReceiptOpenSignal() }
        }
    }

    private func checkReceiptOpenSignal() {
        guard PantryShared.sharedDefaults?.bool(forKey: PantryShared.shouldOpenPantryTab) == true else { return }
        PantryShared.sharedDefaults?.removeObject(forKey: PantryShared.shouldOpenPantryTab)
        selectedTab = 0
    }
}
