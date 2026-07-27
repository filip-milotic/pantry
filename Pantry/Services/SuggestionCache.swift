import Foundation

/// The most recent AI generation, on disk in the app group.
///
/// A plain file rather than SwiftData: this is disposable data keyed on a
/// fingerprint, and it should not cost a schema migration or push CloudKit
/// records for something the next pantry change throws away.
enum SuggestionCache {

    struct Payload: Codable {
        let fingerprint: String
        let generatedAt: Date
        let recipes: [Recipe]
        /// Recipe id (as a UUID string) to its generated steps.
        var steps: [String: [String]]
    }

    private static var fileURL: URL? {
        FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: PantryShared.appGroupID)?
            .appendingPathComponent("recipe-cache.json")
    }

    static func read() -> Payload? {
        guard let fileURL, let data = try? Data(contentsOf: fileURL) else { return nil }
        return try? JSONDecoder().decode(Payload.self, from: data)
    }

    static func write(fingerprint: String, recipes: [Recipe]) {
        // A new generation invalidates the steps cached against the old one.
        save(Payload(fingerprint: fingerprint, generatedAt: .now, recipes: recipes, steps: [:]))
    }

    static func writeSteps(_ steps: [String], for id: UUID) {
        guard var payload = read() else { return }
        payload.steps[id.uuidString] = steps
        save(payload)
    }

    static func clear() {
        guard let fileURL else { return }
        try? FileManager.default.removeItem(at: fileURL)
    }

    private static func save(_ payload: Payload) {
        guard let fileURL, let data = try? JSONEncoder().encode(payload) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}
