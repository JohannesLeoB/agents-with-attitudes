import Core
import SwiftUI

public struct Texts: Equatable, Sendable {
    public let bundle: Bundle

    public init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    public var locale: Locale { Format.locale(of: bundle) }

    public func text(_ key: String) -> Text {
        Text(LocalizedStringKey(key), bundle: bundle)
    }

    public func string(_ key: String) -> String {
        String(localized: String.LocalizationValue(key), bundle: bundle)
    }

    public func format(_ key: String, _ arguments: String...) -> String {
        PlaceholderEngine.fill(string(key), arguments)
    }

    public func format(_ key: String, arguments: [String]) -> String {
        PlaceholderEngine.fill(string(key), arguments)
    }

    public func count(_ key: String, _ number: Int, _ arguments: String...) -> String {
        count(key, number, arguments: arguments)
    }

    public func count(_ key: String, _ number: Int, arguments: [String]) -> String {
        let counted = String(format: bundle.localizedString(forKey: key, value: nil, table: nil), locale: locale, number)
        return PlaceholderEngine.fill(counted, arguments)
    }
}
