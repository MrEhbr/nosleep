import Foundation

final class InMemoryDefaults: UserDefaults {
    private var values: [String: Bool] = [:]

    override func object(forKey key: String) -> Any? { values[key] }
    override func bool(forKey key: String) -> Bool { values[key] ?? false }
    override func set(_ value: Bool, forKey key: String) { values[key] = value }
}
