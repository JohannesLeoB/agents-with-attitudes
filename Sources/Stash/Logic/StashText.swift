import Core
import Foundation

public enum StashText {
    public static func string(_ key: String, _ arguments: String...) -> String {
        PlaceholderEngine.fill(String(localized: String.LocalizationValue(key)), arguments)
    }

    public static func join(_ parts: [String], separator: String = " · ") -> String {
        parts.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }.joined(separator: separator)
    }
}
