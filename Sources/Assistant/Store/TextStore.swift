import Core
import Foundation

public struct TextStore: TextPort {
    public init() {}

    public func text(_ key: String, _ arguments: [String]) -> String {
        PlaceholderEngine.fill(String(localized: String.LocalizationValue(key)), arguments)
    }
}
