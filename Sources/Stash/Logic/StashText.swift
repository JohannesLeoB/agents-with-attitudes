import Core
import Foundation

public enum StashText {
    public static func string(_ key: String, _ arguments: String...) -> String {
        PlaceholderEngine.fill(String(localized: String.LocalizationValue(key)), arguments)
    }
}
