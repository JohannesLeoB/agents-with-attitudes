import Chrome
import Foundation

extension Texts {
    public func say(_ phrase: Phrase) -> String {
        if phrase.key.isEmpty { return phrase.parts.map(say).joined(separator: phrase.separator) }
        if let number = phrase.count { return count(phrase.key, number, arguments: phrase.arguments) }
        return format(phrase.key, arguments: phrase.arguments)
    }
}

extension Appearance {
    public func say(_ phrase: Phrase) -> String { texts.say(phrase) }

    public func item(_ position: Int, _ name: String) -> String {
        name.isEmpty ? format("stash.item.number", String(position)) : format("stash.item.label", String(position), name)
    }
}
