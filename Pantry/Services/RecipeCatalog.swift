import Foundation

/// Loads the bundled recipe file. Decoding is tolerant per entry: one bad
/// recipe drops out rather than blanking the page.
enum RecipeCatalog {

    /// Decoded once and reused. `nonisolated(unsafe)` is sound here — the cache
    /// is only ever written on first access from the main actor.
    nonisolated(unsafe) private static var cached: [Recipe]?

    static func load() throws -> [Recipe] {
        if let cached { return cached }

        guard let url = Bundle.main.url(forResource: "recipes", withExtension: "json") else {
            throw RecipeError.bundleFileNotFound
        }
        let data: Data
        do { data = try Data(contentsOf: url) }
        catch { throw RecipeError.decodingFailed(error) }

        let recipes = try decode(data)
        cached = recipes
        return recipes
    }

    /// Separate from `load` so tests can feed it a literal.
    static func decode(_ data: Data) throws -> [Recipe] {
        do {
            return try JSONDecoder()
                .decode([FailableDecodable<Recipe>].self, from: data)
                .compactMap(\.value)
        } catch {
            throw RecipeError.decodingFailed(error)
        }
    }
}

/// Wrapper that turns a decoding failure into a nil rather than an error,
/// so a malformed element cannot fail the whole array.
struct FailableDecodable<T: Decodable>: Decodable {
    let value: T?

    init(from decoder: Decoder) throws {
        value = try? T(from: decoder)
    }
}
