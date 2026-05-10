import Foundation
enum KeychainService {
    static func save(key: String, value: String) {}
    static func load(key: String) -> String? { nil }
    static func delete(key: String) {}
}
