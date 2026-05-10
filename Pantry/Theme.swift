import SwiftUI

enum Theme {
    // MARK: - Colors
    enum Color {
        static let expiryGood     = SwiftUI.Color.green
        static let expiryWarning  = SwiftUI.Color.orange
        static let expiryCritical = SwiftUI.Color.red
        static let expiryExpired  = SwiftUI.Color(white: 0.4)
        static let frozen         = SwiftUI.Color.blue
        static let defrosted      = SwiftUI.Color.cyan
        static let accent         = SwiftUI.Color.accentColor
        static let cardBackground = SwiftUI.Color(.secondarySystemGroupedBackground)
        static let background     = SwiftUI.Color(.systemGroupedBackground)
    }

    // MARK: - Spacing
    enum Space {
        static let xs: CGFloat  = 4
        static let sm: CGFloat  = 8
        static let md: CGFloat  = 12
        static let lg: CGFloat  = 16
        static let xl: CGFloat  = 24
        static let xxl: CGFloat = 32
    }

    // MARK: - Corner radius
    enum Radius {
        static let card: CGFloat    = 14
        static let button: CGFloat  = 12
        static let chip: CGFloat    = 20
        static let small: CGFloat   = 8
    }
}

// MARK: - ExpiryStatus color helper
extension ExpiryStatus {
    var color: Color {
        switch self {
        case .good:     return Theme.Color.expiryGood
        case .warning:  return Theme.Color.expiryWarning
        case .critical: return Theme.Color.expiryCritical
        case .expired:  return Theme.Color.expiryExpired
        }
    }
}
