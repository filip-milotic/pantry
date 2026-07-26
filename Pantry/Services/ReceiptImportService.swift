import UIKit
import SwiftData

@MainActor
final class ReceiptImportService {
    static let shared = ReceiptImportService()
    private let ai = AIExtractionService()

    /// Where PantryShare drops a PDF shared from another app (Kivra).
    static var pendingReceiptURL: URL? {
        guard let container = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: PantryShared.appGroupID
        ) else { return nil }
        let url = container.appendingPathComponent("pending_receipt.pdf")
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    static var hasPendingReceipt: Bool { pendingReceiptURL != nil }

    static func clearPendingReceipt() {
        guard let url = pendingReceiptURL else { return }
        try? FileManager.default.removeItem(at: url)
    }

    // MARK: - Import

    func importItems(from image: UIImage, into context: ModelContext) async throws -> [PantryItem] {
        let result = try await ai.extractDetailed(from: image)
        return try insert(result.items, into: context)
    }

    /// Consumes the PDF left by the share extension, then removes it so a
    /// stale receipt can't be imported twice.
    func importPendingReceipt(into context: ModelContext) async throws -> [PantryItem] {
        guard let url = Self.pendingReceiptURL else { return [] }
        defer { Self.clearPendingReceipt() }
        let result = try await ai.extractDetailed(fromPDF: url)
        return try insert(result.items, into: context)
    }

    // MARK: - Persistence

    private func insert(_ extracted: [ExtractedReceiptItem], into context: ModelContext) throws -> [PantryItem] {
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
