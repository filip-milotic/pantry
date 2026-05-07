import Foundation
import SwiftUI

// MARK: - Model

struct PantryCategory: Identifiable, Codable, Hashable {
    let id: String
    var displayNameEn: String
    var displayNameSv: String
    var isVisible: Bool
    var sortOrder: Int
    let isSystem: Bool
    var defaultDuration: Int

    var displayName: String { S.isSv ? displayNameSv : displayNameEn }
}

// MARK: - System defaults

extension PantryCategory {
    static let systemDefaults: [PantryCategory] = [
        .init(id: "Berries",               displayNameEn: "Berries",               displayNameSv: "Bär",                        isVisible: true, sortOrder: 0,  isSystem: true, defaultDuration: 4),
        .init(id: "Fruit",                 displayNameEn: "Fruit",                 displayNameSv: "Frukt",                      isVisible: true, sortOrder: 1,  isSystem: true, defaultDuration: 7),
        .init(id: "Leafy greens",          displayNameEn: "Leafy greens",          displayNameSv: "Bladgrönsaker",              isVisible: true, sortOrder: 2,  isSystem: true, defaultDuration: 5),
        .init(id: "Root vegetables",       displayNameEn: "Root vegetables",       displayNameSv: "Rotfrukter",                 isVisible: true, sortOrder: 3,  isSystem: true, defaultDuration: 14),
        .init(id: "Other vegetables",      displayNameEn: "Other vegetables",      displayNameSv: "Övriga grönsaker",           isVisible: true, sortOrder: 4,  isSystem: true, defaultDuration: 7),
        .init(id: "Herbs",                 displayNameEn: "Herbs",                 displayNameSv: "Örter & kryddgrönt",         isVisible: true, sortOrder: 5,  isSystem: true, defaultDuration: 7),
        .init(id: "Dairy – milk & yoghurt",displayNameEn: "Dairy – milk & yoghurt",displayNameSv: "Mejeri – mjölk & yoghurt",  isVisible: true, sortOrder: 6,  isSystem: true, defaultDuration: 7),
        .init(id: "Dairy – cheese",        displayNameEn: "Dairy – cheese",        displayNameSv: "Mejeri – ost",               isVisible: true, sortOrder: 7,  isSystem: true, defaultDuration: 21),
        .init(id: "Meat",                  displayNameEn: "Meat",                  displayNameSv: "Kött & chark",               isVisible: true, sortOrder: 8,  isSystem: true, defaultDuration: 3),
        .init(id: "Fish & seafood",        displayNameEn: "Fish & seafood",        displayNameSv: "Fisk & skaldjur",            isVisible: true, sortOrder: 9,  isSystem: true, defaultDuration: 2),
        .init(id: "Eggs",                  displayNameEn: "Eggs",                  displayNameSv: "Ägg",                        isVisible: true, sortOrder: 10, isSystem: true, defaultDuration: 21),
        .init(id: "Bread & bakery",        displayNameEn: "Bread & bakery",        displayNameSv: "Bröd & bageri",              isVisible: true, sortOrder: 11, isSystem: true, defaultDuration: 5),
        .init(id: "Frozen",                displayNameEn: "Frozen",                displayNameSv: "Fryst",                      isVisible: true, sortOrder: 12, isSystem: true, defaultDuration: 180),
        .init(id: "Condiments & sauces",   displayNameEn: "Condiments & sauces",   displayNameSv: "Såser & kondiment",          isVisible: true, sortOrder: 13, isSystem: true, defaultDuration: 90),
        .init(id: "Leftovers",             displayNameEn: "Leftovers",             displayNameSv: "Matrester",                  isVisible: true, sortOrder: 14, isSystem: true, defaultDuration: 3),
        .init(id: "Other",                 displayNameEn: "Other",                 displayNameSv: "Övrigt",                     isVisible: true, sortOrder: 15, isSystem: true, defaultDuration: 7),
    ]

    // Maps legacy free-text category strings to the new system IDs.
    static func canonical(_ raw: String) -> String {
        let knownIDs = Set(systemDefaults.map(\.id))
        if knownIDs.contains(raw) { return raw }

        let explicit: [String: String] = [
            "other fruit":       "Fruit",
            "dairy – milk":      "Dairy – milk & yoghurt",
            "dairy - milk":      "Dairy – milk & yoghurt",
            "bread":             "Bread & bakery",
            "leafy greens":      "Leafy greens",
            "root vegetables":   "Root vegetables",
            "berries":           "Berries",
            "dairy – cheese":    "Dairy – cheese",
            "dairy - cheese":    "Dairy – cheese",
            "meat":              "Meat",
            "leftovers":         "Leftovers",
            "other":             "Other",
        ]
        let lower = raw.lowercased()
        if let mapped = explicit[lower] { return mapped }

        // Case-insensitive match against system IDs
        if let match = knownIDs.first(where: { $0.lowercased() == lower }) { return match }

        // Unknown custom string — keep as-is
        return raw
    }
}

// MARK: - Service

@Observable
final class CategoryService {
    private static let defaultsKey = "pantry_categories_v1"

    private(set) var categories: [PantryCategory] = []

    init() { load() }

    // MARK: - Accessors

    var visibleCategories: [PantryCategory] {
        categories.filter(\.isVisible).sorted { $0.sortOrder < $1.sortOrder }
    }

    func displayName(for id: String) -> String {
        categories.first(where: { $0.id == id })?.displayName ?? id
    }

    func defaultDuration(for id: String) -> Int {
        categories.first(where: { $0.id == id })?.defaultDuration ?? 7
    }

    // MARK: - Mutations (used by CategorySettingsView)

    func move(in list: [PantryCategory], fromOffsets: IndexSet, toOffset: Int) {
        var reordered = list
        reordered.move(fromOffsets: fromOffsets, toOffset: toOffset)
        for (idx, cat) in reordered.enumerated() {
            if let i = categories.firstIndex(where: { $0.id == cat.id }) {
                categories[i].sortOrder = idx
            }
        }
        save()
    }

    func setVisibility(id: String, visible: Bool) {
        guard let i = categories.firstIndex(where: { $0.id == id }) else { return }
        let currentlyVisible = categories.filter(\.isVisible).count
        if !visible && currentlyVisible <= 1 { return }
        categories[i].isVisible = visible
        save()
    }

    func addCustom(name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        guard !categories.contains(where: { $0.id == trimmed }) else { return }
        let nextOrder = (categories.map(\.sortOrder).max() ?? -1) + 1
        categories.append(PantryCategory(
            id: trimmed,
            displayNameEn: trimmed,
            displayNameSv: trimmed,
            isVisible: true,
            sortOrder: nextOrder,
            isSystem: false,
            defaultDuration: 7
        ))
        save()
    }

    func deleteCustom(id: String) {
        categories.removeAll { $0.id == id && !$0.isSystem }
        save()
    }

    // MARK: - Persistence

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: Self.defaultsKey),
              let saved = try? JSONDecoder().decode([PantryCategory].self, from: data)
        else {
            categories = PantryCategory.systemDefaults
            return
        }
        var merged = saved
        let savedIDs = Set(saved.map(\.id))
        var nextOrder = (saved.map(\.sortOrder).max() ?? -1) + 1
        for cat in PantryCategory.systemDefaults where !savedIDs.contains(cat.id) {
            var newCat = cat
            newCat.sortOrder = nextOrder
            merged.append(newCat)
            nextOrder += 1
        }
        categories = merged
    }

    func save() {
        guard let data = try? JSONEncoder().encode(categories) else { return }
        UserDefaults.standard.set(data, forKey: Self.defaultsKey)
    }
}
