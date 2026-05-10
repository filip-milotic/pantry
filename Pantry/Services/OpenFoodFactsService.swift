import Foundation

struct OFFProduct {
    var name: String
    var brand: String
    var category: String
}

enum OpenFoodFactsService {
    private static let baseURL = "https://world.openfoodfacts.org/api/v2/product/"

    static func lookup(barcode: String) async -> OFFProduct? {
        guard let url = URL(string: "\(baseURL)\(barcode).json?fields=product_name,brands,categories_tags") else { return nil }
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
            let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
            guard let product = json?["product"] as? [String: Any],
                  let status = json?["status"] as? Int, status == 1 else { return nil }

            let name = product["product_name"] as? String ?? ""
            let brand = (product["brands"] as? String)?
                .components(separatedBy: ",").first?
                .trimmingCharacters(in: .whitespaces) ?? ""
            let rawCategory = (product["categories_tags"] as? [String])?.first ?? ""
            let category = PantryCategory.canonical(
                rawCategory.replacingOccurrences(of: "en:", with: "").capitalized
            )
            guard !name.isEmpty else { return nil }
            return OFFProduct(name: name, brand: brand, category: category)
        } catch {
            return nil
        }
    }
}
