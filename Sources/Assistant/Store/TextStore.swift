import Core
import Foundation

public struct TextStore: TextPort {
    public init() {}

    public func text(_ key: String, _ arguments: [String]) -> String {
        PlaceholderEngine.fill(String(localized: String.LocalizationValue(key)), arguments)
    }

    public func count(_ key: String, _ number: Int, _ arguments: [String]) -> String {
        PlaceholderEngine.fill(String(format: String(localized: String.LocalizationValue(key)), locale: .current, number), arguments)
    }
}
