import UIKit
struct ExtractedReceiptItem {
    var name: String
    var category: String
}
struct AIExtractionService {
    func extract(from image: UIImage) async throws -> [ExtractedReceiptItem] { [] }
}
