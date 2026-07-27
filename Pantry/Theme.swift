import SwiftUI
import Foundation
import SwiftData
#if canImport(UIKit)
import UIKit
#endif
#if canImport(WidgetKit)
import WidgetKit
#endif

// MARK: - Design Tokens — Pantry warm cream / butter-amber palette

extension Color {
    // Brand
    static let pantryAccent     = Color.pantryHex("#C28A1F")   // butter-amber, primary CTA
    static let pantryAccentSoft = Color.pantryHex("#E8B33C")   // soft amber
    static let pantryAccentBg   = Color.pantryAdaptive(light: "rgba(232,179,60,0.16)", dark: "rgba(232,179,60,0.18)")
    static let pantryOnAccent   = Color.pantryHex("#1F1B16")   // dark ink on amber

    // Surfaces
    static let pantryBg         = Color.pantryAdaptive(light: "#FBF6EA", dark: "#161310")
    static let pantryBgGroup    = Color.pantryAdaptive(light: "#F4EEDB", dark: "#0E0C0A")
    static let pantrySurface    = Color.pantryAdaptive(light: "#FFFFFF",  dark: "#221E18")
    static let pantrySurfaceAlt = Color.pantryAdaptive(light: "#FBF7EB",  dark: "#2A251D")

    // Ink
    static let pantryText       = Color.pantryAdaptive(light: "#1F1B16", dark: "#F5EDDC")
    static let pantryTextMuted  = Color.pantryAdaptive(light: "rgba(60,50,40,0.66)",  dark: "rgba(245,237,220,0.62)")
    static let pantryTextDim    = Color.pantryAdaptive(light: "rgba(60,50,40,0.42)",  dark: "rgba(245,237,220,0.38)")
    static let pantrySep        = Color.pantryAdaptive(light: "rgba(60,50,40,0.10)",  dark: "rgba(245,237,220,0.10)")
    static let pantrySepStrong  = Color.pantryAdaptive(light: "rgba(60,50,40,0.18)",  dark: "rgba(245,237,220,0.18)")

    // Freshness — sage → butter → burnt orange → clay red
    static let pantryFresh      = Color.pantryAdaptive(light: "#7A9A5F",  dark: "#9BBC7A")
    static let pantryFreshBg    = Color.pantryAdaptive(light: "rgba(122,154,95,0.16)",  dark: "rgba(155,188,122,0.18)")
    static let pantrySoon       = Color.pantryAdaptive(light: "#D9A33A",  dark: "#E5BB54")
    static let pantrySoonBg     = Color.pantryAdaptive(light: "rgba(217,163,58,0.18)",  dark: "rgba(229,187,84,0.20)")
    static let pantryExpiring   = Color.pantryAdaptive(light: "#C8772E",  dark: "#E0935A")
    static let pantryExpiringBg = Color.pantryAdaptive(light: "rgba(200,119,46,0.18)", dark: "rgba(224,147,90,0.18)")
    static let pantryExpired    = Color.pantryAdaptive(light: "#B94A3A",  dark: "#D67567")
    static let pantryExpiredBg  = Color.pantryAdaptive(light: "rgba(185,74,58,0.16)",  dark: "rgba(214,117,103,0.18)")

    // Frozen — steel-slate, complements the amber palette
    static let pantryFrozen   = Color.pantryAdaptive(light: "#6B9BB5", dark: "#8ABACD")
    static let pantryFrozenBg = Color.pantryAdaptive(light: "rgba(107,155,181,0.14)", dark: "rgba(138,186,205,0.16)")

    // Legacy aliases for existing call sites
    static var expiryExpired:  Color { pantryExpired }
    static var expiryCritical: Color { pantryExpiring }
    static var expiryWarning:  Color { pantrySoon }
    static var expiryGood:     Color { pantryFresh }
}

// MARK: - Color factory helpers

extension Color {
    /// Parse a hex string (#RRGGBB) into a Color.
    static func pantryHex(_ hex: String) -> Color {
        let h = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: h).scanHexInt64(&int)
        return Color(
            red:   Double((int >> 16) & 0xFF) / 255,
            green: Double((int >> 8)  & 0xFF) / 255,
            blue:  Double(int         & 0xFF) / 255
        )
    }

    /// Adaptive color that switches between light and dark strings (#hex or rgba(r,g,b,a)).
    static func pantryAdaptive(light: String, dark: String) -> Color {
#if canImport(UIKit)
        return Color(UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? .pantryParseString(dark)
                : .pantryParseString(light)
        })
#else
        // Fallback for non-UIKit targets: use light value
        return pantryParseSwiftUIColor(light)
#endif
    }

    private static func pantryParseSwiftUIColor(_ s: String) -> Color {
        if s.hasPrefix("rgba") {
            let nums = s.dropFirst(5).dropLast()
                .split(separator: ",")
                .compactMap { Double($0.trimmingCharacters(in: .whitespaces)) }
            guard nums.count == 4 else { return .primary }
            return Color(red: nums[0]/255, green: nums[1]/255, blue: nums[2]/255, opacity: nums[3])
        }
        return pantryHex(s)
    }
}

#if canImport(UIKit)
private extension UIColor {
    static func pantryParseString(_ s: String) -> UIColor {
        if s.hasPrefix("rgba") {
            let nums = s.dropFirst(5).dropLast()
                .split(separator: ",")
                .compactMap { Double($0.trimmingCharacters(in: .whitespaces)) }
            guard nums.count == 4 else { return .label }
            return UIColor(red: nums[0]/255, green: nums[1]/255, blue: nums[2]/255, alpha: nums[3])
        }
        let h = s.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: h).scanHexInt64(&int)
        return UIColor(
            red:   CGFloat((int >> 16) & 0xFF) / 255,
            green: CGFloat((int >> 8)  & 0xFF) / 255,
            blue:  CGFloat(int         & 0xFF) / 255,
            alpha: 1
        )
    }
}
#endif

// MARK: - ExpiryStatus helpers

extension ExpiryStatus {
    var color: Color {
        switch self {
        case .expired:  return .pantryExpired
        case .critical: return .pantryExpiring
        case .warning:  return .pantrySoon
        case .good:     return .pantryFresh
        }
    }

    var bgColor: Color {
        switch self {
        case .expired:  return .pantryExpiredBg
        case .critical: return .pantryExpiringBg
        case .warning:  return .pantrySoonBg
        case .good:     return .pantryFreshBg
        }
    }

    var icon: String {
        switch self {
        case .expired:  return "xmark.circle.fill"
        case .critical: return "exclamationmark.circle.fill"
        case .warning:  return "clock.fill"
        case .good:     return "checkmark.circle.fill"
        }
    }

    var sectionTitle: String {
        switch self {
        case .expired:  return "Utgånget"
        case .critical: return "Går ut snart"
        case .warning:  return "Använd denna vecka"
        case .good:     return "Allt bra"
        }
    }
}

// MARK: - Freshness helpers (mirrors tokens.jsx freshnessState / freshnessLabel)

func freshnessColor(for days: Int) -> Color {
    if days < 0  { return .pantryExpired }
    if days <= 2 { return .pantryExpiring }
    if days <= 5 { return .pantrySoon }
    return .pantryFresh
}

func freshnessBgColor(for days: Int) -> Color {
    if days < 0  { return .pantryExpiredBg }
    if days <= 2 { return .pantryExpiringBg }
    if days <= 5 { return .pantrySoonBg }
    return .pantryFreshBg
}

// MARK: - Date Mode

enum DateModePreference: String, CaseIterable {
    case daysSincePurchase
    case estimatedDaysLeft
    case both

    var title: String {
        switch self {
        case .daysSincePurchase: return "Dagar sedan köp"
        case .estimatedDaysLeft: return "Uppskattade dagar kvar"
        case .both:              return "Båda"
        }
    }

    var icon: String {
        switch self {
        case .daysSincePurchase: return "calendar.badge.clock"
        case .estimatedDaysLeft: return "timer"
        case .both:              return "clock.arrow.2.circlepath"
        }
    }
}

// MARK: - Locale & Date formatting

extension Locale {
    static let pantryEuropean = Locale(identifier: "en_GB")
}

extension Date {
    func pantryDisplayString() -> String {
        Self.pantryDateFormatter.string(from: self)
    }

    private static let pantryDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = .pantryEuropean
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "dd/MM/yyyy"
        return formatter
    }()
}

// MARK: - Shared container helpers

enum PantryShared {
    static let appGroupID = "group.pantry.shared"
    static let widgetKind = "PantryOverviewWidget"
    static let dateModePreferenceKey = "dateModePreference"
    static let sharedDefaults = UserDefaults(suiteName: appGroupID)

    static let schema = Schema([
        PantryItem.self,
        ConsumptionLog.self,
        ShoppingListItem.self,
        ShoppingList.self,
        SavedRecipe.self
    ])

    static func makeModelContainer() -> ModelContainer {
        // In the simulator, CloudKit containers block for ~30s waiting for iCloud auth
        // before throwing, stalling App.init() and showing a white screen. Skip them.
        #if targetEnvironment(simulator)
        let configurations: [ModelConfiguration] = [
            ModelConfiguration(
                schema: schema,
                groupContainer: .identifier(appGroupID),
                cloudKitDatabase: .none
            ),
            ModelConfiguration(
                schema: schema,
                groupContainer: .none,
                cloudKitDatabase: .none
            )
        ]
        #else
        let configurations: [ModelConfiguration] = [
            ModelConfiguration(
                schema: schema,
                groupContainer: .identifier(appGroupID),
                cloudKitDatabase: .automatic
            ),
            ModelConfiguration(
                schema: schema,
                groupContainer: .identifier(appGroupID),
                cloudKitDatabase: .none
            ),
            ModelConfiguration(
                schema: schema,
                groupContainer: .none,
                cloudKitDatabase: .automatic
            ),
            ModelConfiguration(
                schema: schema,
                groupContainer: .none,
                cloudKitDatabase: .none
            )
        ]
        #endif

        for configuration in configurations {
            #if canImport(WidgetKit)
            if let container = try? ModelContainer(
                for: schema,
                configurations: [configuration]
            ) {
                return container
            }
            #else
            if let container = try? ModelContainer(
                for: schema,
                migrationPlan: PantryMigrationPlan.self,
                configurations: [configuration]
            ) {
                return container
            }
            #endif
        }

        return try! ModelContainer(for: schema, configurations: [
            ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        ])
    }

    static func makeWidgetModelContainer() -> ModelContainer? {
        let configurations: [ModelConfiguration] = [
            ModelConfiguration(
                schema: schema,
                groupContainer: .identifier(appGroupID),
                cloudKitDatabase: .none
            ),
            ModelConfiguration(
                schema: schema,
                groupContainer: .none,
                cloudKitDatabase: .none
            ),
            ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        ]
        for configuration in configurations {
            if let container = try? ModelContainer(for: schema, configurations: [configuration]) {
                return container
            }
        }
        return nil
    }

    static func storedDateModePreference() -> DateModePreference {
        let rawValue = sharedDefaults?.string(forKey: dateModePreferenceKey)
            ?? UserDefaults.standard.string(forKey: dateModePreferenceKey)
        return DateModePreference(rawValue: rawValue ?? "") ?? .estimatedDaysLeft
    }

    static func deepLinkURL(for itemID: UUID?) -> URL? {
        guard let itemID else { return URL(string: "pantry://home") }
        return URL(string: "pantry://item/\(itemID.uuidString)")
    }

    static func isPantryURL(_ url: URL) -> Bool {
        url.scheme == "pantry"
    }

    static func deepLinkedItemID(from url: URL) -> UUID? {
        guard url.scheme == "pantry", url.host == "item" else { return nil }
        let identifier = url.pathComponents.dropFirst().first ?? url.lastPathComponent
        return UUID(uuidString: identifier)
    }

    static func categorySymbol(for category: String) -> String {
        let lowercased = category.lowercased()

        if lowercased.contains("berr") || lowercased.contains("bär") {
            return "circle.grid.2x2.fill"
        }
        if lowercased.contains("fruit") || lowercased.contains("frukt") {
            return "apple.logo"
        }
        if lowercased.contains("leaf") || lowercased.contains("green") || lowercased.contains("salad") || lowercased.contains("sallad") {
            return "leaf.fill"
        }
        if lowercased.contains("root") || lowercased.contains("potato") || lowercased.contains("carrot") || lowercased.contains("morot") || lowercased.contains("potatis") {
            return "carrot.fill"
        }
        if lowercased.contains("milk") || lowercased.contains("mjölk") {
            return "waterbottle.fill"
        }
        if lowercased.contains("cheese") || lowercased.contains("ost") {
            return "circle.grid.3x3.fill"
        }
        if lowercased.contains("dairy") || lowercased.contains("mejeri") {
            return "drop.fill"
        }
        if lowercased.contains("meat") || lowercased.contains("chicken") || lowercased.contains("fish") || lowercased.contains("kött") || lowercased.contains("fisk") {
            return "fork.knife.circle.fill"
        }
        if lowercased.contains("bread") || lowercased.contains("bröd") {
            return "takeoutbag.and.cup.and.straw.fill"
        }
        if lowercased.contains("leftover") || lowercased.contains("rester") {
            return "takeoutbag.and.cup.and.straw.fill"
        }

        return "basket.fill"
    }

    static func reloadWidgets() {
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadTimelines(ofKind: widgetKind)
        #endif
    }

    // MARK: - Receipt open signal (written by share extension, read by main app)
    static let shouldOpenPantryTab = "shouldOpenPantryTab"
}

// MARK: - Design token namespaces (spacing, radius, semantic colors)

enum Theme {
    enum Space {
        static let xs: CGFloat  = 4
        static let sm: CGFloat  = 8
        static let md: CGFloat  = 12
        static let lg: CGFloat  = 16
        static let xl: CGFloat  = 24
        static let xxl: CGFloat = 32
    }

    enum Radius {
        static let card: CGFloat    = 14
        static let button: CGFloat  = 12
        static let chip: CGFloat    = 20
        static let small: CGFloat   = 8
    }

    enum Color {
        static let expiryGood     = SwiftUI.Color.pantryFresh
        static let expiryWarning  = SwiftUI.Color.pantrySoon
        static let expiryCritical = SwiftUI.Color.pantryExpiring
        static let expiryExpired  = SwiftUI.Color.pantryExpired
        static let frozen         = SwiftUI.Color.pantryFrozen
        static let defrosted      = SwiftUI.Color.pantrySoon
        static let accent         = SwiftUI.Color.pantryAccent
        static let cardBackground = SwiftUI.Color(.secondarySystemGroupedBackground)
        static let background     = SwiftUI.Color(.systemGroupedBackground)
    }
}
