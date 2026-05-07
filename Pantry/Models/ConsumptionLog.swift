import Foundation
import SwiftData

@Model
final class ConsumptionLog {
    var id: UUID
    var productName: String
    var category: String
    var addedDate: Date
    var loggedDate: Date
    var actualDuration: Int
    var outcomeRaw: String

    init(productName: String, category: String, addedDate: Date, loggedDate: Date, actualDuration: Int, outcome: LogOutcome) {
        self.id = UUID()
        self.productName = productName
        self.category = category
        self.addedDate = addedDate
        self.loggedDate = loggedDate
        self.actualDuration = actualDuration
        self.outcomeRaw = outcome.rawValue
    }

    var outcome: LogOutcome {
        get { LogOutcome(rawValue: outcomeRaw) ?? .consumed }
        set { outcomeRaw = newValue.rawValue }
    }
}

enum LogOutcome: String, Codable {
    case consumed
    case discarded
}
