import UIKit
import SwiftData

@MainActor
final class ReceiptImportService {
    static let shared = ReceiptImportService()
    private let ai = AIExtractionService()

    func importItems(from image: UIImage, into context: ModelContext) async throws -> [PantryItem] {
        let extracted = try await ai.extract(from: image)
        let now = Date()
        let items = extracted.map { e in
            PantryItem(
                name: e.name,
                expiryDate: Calendar.current.date(byAdding: .day, value: 7, to: now) ?? now,
                category: PantryCategory.canonical(e.category),
                needsDateTriage: true,
                source: "receipt",
                purchaseDate: now
            )
        }
        items.forEach { context.insert($0) }
        try context.save()
        return items
    }
}
