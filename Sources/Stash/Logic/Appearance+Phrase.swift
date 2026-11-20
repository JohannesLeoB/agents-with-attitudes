import Chrome
import Foundation

extension Appearance {
    public func say(_ phrase: Phrase) -> String {
        if phrase.key.isEmpty { return phrase.parts.map(say).joined(separator: phrase.separator) }
        if let number = phrase.count { return count(phrase.key, number, arguments: phrase.arguments) }
        return format(phrase.key, arguments: phrase.arguments)
    }
}
