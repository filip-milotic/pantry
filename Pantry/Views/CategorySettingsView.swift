import SwiftUI
struct CategorySettingsView: View {
    @Bindable var service: CategoryService
    var body: some View { Text("Category Settings").navigationTitle(S.catSettingsTitle) }
}
