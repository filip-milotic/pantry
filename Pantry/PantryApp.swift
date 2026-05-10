import SwiftUI
import SwiftData

// MARK: - Shared defaults (used by both main app and share extension)
enum PantryShared {
    static let suiteName = "group.se.gu.pantry"
    static var sharedDefaults: UserDefaults? { UserDefaults(suiteName: suiteName) }

    enum Keys {
        static let appLanguage          = "app_language"
        static let shouldOpenPantryTab  = "shouldOpenPantryTab"
    }
}

// MARK: - App

@main
struct PantryApp: App {
    let container: ModelContainer

    init() {
        do {
            container = try ModelContainer(
                for: PantryItem.self, ConsumptionLog.self, ShoppingListItem.self,
                migrationPlan: PantryMigrationPlan.self
            )
        } catch {
            fatalError("Failed to create ModelContainer: \(error)")
        }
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
        guard PantryShared.sharedDefaults?.bool(forKey: PantryShared.Keys.shouldOpenPantryTab) == true else { return }
        PantryShared.sharedDefaults?.removeObject(forKey: PantryShared.Keys.shouldOpenPantryTab)
        selectedTab = 0
    }
}
