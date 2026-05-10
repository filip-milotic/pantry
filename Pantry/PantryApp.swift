import SwiftUI
import SwiftData

// MARK: - App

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

// MARK: - Root tab view

struct RootView: View {
    @State private var selectedTab = 0
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView(selection: $selectedTab) {
            NavigationStack {
                HomeView()
            }
            .tabItem { Label(S.pantry, systemImage: "refrigerator") }
            .tag(0)

            NavigationStack {
                ShoppingListView()
            }
            .tabItem { Label(S.shoppingList, systemImage: "cart") }
            .tag(1)

            NavigationStack {
                RecipesView()
            }
            .tabItem { Label(S.recipesTab, systemImage: "fork.knife") }
            .tag(2)

            NavigationStack {
                StatisticsView()
            }
            .tabItem { Label(S.statistics, systemImage: "chart.bar") }
            .tag(3)

            NavigationStack {
                SettingsView()
            }
            .tabItem { Label(S.settingsTitle, systemImage: "gearshape") }
            .tag(4)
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
