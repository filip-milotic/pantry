import Foundation

enum CategoryDefaults {

    static func defaultDuration(for category: String) -> Int {
        PantryCategory.systemDefaults
            .first(where: { $0.id == category })?.defaultDuration ?? 7
    }

    // Returns ordered shelf-life chip values (days) for fresh-produce items.
    // The second element in the returned array is the pre-selected default.
    static func shelfLifeChips(for categoryID: String) -> [Int] {
        switch categoryID {
        case "Berries":            return [2, 4, 7]
        case "Fruit":              return [3, 7, 14]
        case "Leafy greens":       return [2, 4, 7]
        case "Root vegetables":    return [7, 14, 21]
        case "Other vegetables":   return [3, 7, 14]
        case "Herbs":              return [3, 7, 14]
        case "Bread & bakery":     return [2, 5, 7]
        case "Meat":               return [1, 2, 3]
        case "Fish & seafood":     return [1, 2, 3]
        case "Leftovers":          return [1, 3, 5]
        default:                   return [3, 7, 14, 30]
        }
    }

    // Index into shelfLifeChips(for:) that should be selected by default.
    static func defaultChipIndex(for categoryID: String) -> Int {
        switch categoryID {
        case "Fish & seafood": return 0   // 1d
        default:               return 1   // second chip is always the safe default
        }
    }

    // Suggested number of fridge days after defrosting, used to pre-fill the stepper.
    static func postFreezeDefaultDays(for categoryID: String) -> Int {
        switch categoryID {
        case "Fish & seafood":     return 1
        case "Meat":               return 2
        case "Dairy – milk & yoghurt", "Dairy – cheese": return 2
        case "Bread & bakery":     return 3
        default:                   return 3
        }
    }
}
