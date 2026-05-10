import Foundation
final class NotificationService {
    static let shared = NotificationService()
    func scheduleIfNeeded(for item: PantryItem) {}
    func cancelAll(for item: PantryItem) {}
}
