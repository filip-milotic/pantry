import Foundation
import SwiftData

enum DateModePreference: String, CaseIterable {
    case daysSincePurchase = "daysSincePurchase"
    case estimatedDaysLeft = "estimatedDaysLeft"
    case both              = "both"
}

enum FreezeState {
    case normal, frozen, defrosted
}

@Model
final class PantryItem {
    var id: UUID
    var name: String
    var brand: String
    var category: String
    var barcode: String
    var expiryDate: Date
    var addedDate: Date
    var quantity: Int
    var estimatedDuration: Int?
    var dateModeRaw: String?
    var noExpiryDate: Bool = false
    var isFrozen: Bool = false
    var expiryDateUnknown: Bool = false
    var needsDateTriage: Bool = false
    var source: String?
    var purchaseDate: Date?
    var frozenDate: Date?
    var defrostedDate: Date?
    var postFreezeExpiryDays: Int?
    var originalExpiryDate: Date?

    init(
        name: String,
        expiryDate: Date,
        barcode: String = "",
        brand: String = "",
        category: String = "",
        quantity: Int = 1,
        estimatedDuration: Int? = nil,
        dateMode: DateModePreference? = nil,
        noExpiryDate: Bool = false,
        isFrozen: Bool = false,
        expiryDateUnknown: Bool = false,
        needsDateTriage: Bool = false,
        source: String? = nil,
        purchaseDate: Date? = nil,
        frozenDate: Date? = nil,
        defrostedDate: Date? = nil,
        postFreezeExpiryDays: Int? = nil,
        originalExpiryDate: Date? = nil
    ) {
        self.id = UUID()
        self.name = name
        self.expiryDate = expiryDate
        self.barcode = barcode
        self.brand = brand
        self.category = category
        self.quantity = quantity
        self.addedDate = Date()
        self.estimatedDuration = estimatedDuration
        self.dateModeRaw = dateMode?.rawValue
        self.noExpiryDate = noExpiryDate
        self.isFrozen = isFrozen
        self.expiryDateUnknown = expiryDateUnknown
        self.needsDateTriage = needsDateTriage
        self.source = source
        self.purchaseDate = purchaseDate
        self.frozenDate          = frozenDate
        self.defrostedDate       = defrostedDate
        self.postFreezeExpiryDays = postFreezeExpiryDays
        self.originalExpiryDate  = originalExpiryDate
    }

    var dateMode: DateModePreference? {
        get { dateModeRaw.flatMap { DateModePreference(rawValue: $0) } }
        set { dateModeRaw = newValue?.rawValue }
    }

    var daysUntilExpiry: Int {
        let cal = Calendar.current
        return cal.dateComponents(
            [.day],
            from: cal.startOfDay(for: .now),
            to: cal.startOfDay(for: expiryDate)
        ).day ?? 0
    }

    var daysSincePurchase: Int {
        let cal = Calendar.current
        return max(0, cal.dateComponents(
            [.day],
            from: cal.startOfDay(for: addedDate),
            to: cal.startOfDay(for: .now)
        ).day ?? 0)
    }

    var estimatedDaysRemaining: Int? {
        guard let duration = estimatedDuration else { return nil }
        return duration - daysSincePurchase
    }

    var expiryStatus: ExpiryStatus {
        switch daysUntilExpiry {
        case ..<0: return .expired
        case 0...3: return .critical
        case 4...7: return .warning
        default: return .good
        }
    }

    var estimatedExpiryStatus: ExpiryStatus {
        guard let remaining = estimatedDaysRemaining else { return expiryStatus }
        switch remaining {
        case ..<0: return .expired
        case 0...3: return .critical
        case 4...7: return .warning
        default: return .good
        }
    }

    var freezeState: FreezeState {
        if isFrozen { return .frozen }
        if defrostedDate != nil { return .defrosted }
        return .normal
    }

    var isDefrosted: Bool { freezeState == .defrosted }

    func freeze() {
        if originalExpiryDate == nil { originalExpiryDate = expiryDate }
        isFrozen     = true
        frozenDate   = Date()
        defrostedDate       = nil
        postFreezeExpiryDays = nil
    }

    func moveToFridge(days: Int) {
        let now = Date()
        isFrozen             = false
        defrostedDate        = now
        postFreezeExpiryDays = days
        expiryDate           = Calendar.current.date(byAdding: .day, value: days, to: now) ?? now
    }

    func restoreOriginalDate() {
        guard let orig = originalExpiryDate else { return }
        isFrozen             = false
        expiryDate           = orig
        frozenDate           = nil
        defrostedDate        = nil
        postFreezeExpiryDays = nil
        // originalExpiryDate is intentionally left set
    }
}

enum ExpiryStatus {
    case expired, critical, warning, good
}
