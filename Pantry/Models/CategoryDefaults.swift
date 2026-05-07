import Foundation

// Legacy shim — all data now lives in PantryCategory.systemDefaults.
// Kept only for call sites that haven't been migrated to CategoryService yet.
enum CategoryDefaults {
    static func defaultDuration(for category: String) -> Int {
        PantryCategory.systemDefaults
            .first(where: { $0.id == category })?.defaultDuration ?? 7
    }
}
