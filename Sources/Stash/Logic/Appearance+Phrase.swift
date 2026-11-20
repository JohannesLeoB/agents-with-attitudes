import Chrome
import Foundation

extension Appearance {
    public func say(_ phrase: Phrase) -> String {
        phrase.key.isEmpty ? phrase.parts.map(say).joined(separator: phrase.separator) : format(phrase.key, arguments: phrase.arguments)
    }
}
