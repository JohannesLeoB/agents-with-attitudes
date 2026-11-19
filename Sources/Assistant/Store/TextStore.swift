import Core
import Foundation
import GRDB
import Hub
import Storage

public struct TextStore: TextPort {
    public init() {}

    public func text(_ key: String, _ arguments: [String]) -> String {
        PlaceholderEngine.fill(String(localized: String.LocalizationValue(key)), arguments)
    }
}
