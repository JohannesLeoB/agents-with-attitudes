import Foundation

public extension Dictionary where Key == String, Value == String {
    func string(_ key: String) -> String {
        self[key]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    func int(_ key: String) -> Int {
        let value = string(key)
        if let int = Int(value) { return int }
        if let double = Double(value) { return Int(exactly: double.rounded(.towardZero)) ?? 0 }
        return 0
    }
}
