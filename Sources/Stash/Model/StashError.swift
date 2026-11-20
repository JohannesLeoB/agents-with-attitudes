import Foundation

public struct StashError: Error, Equatable, Sendable {
    public let phrase: Phrase

    public init(_ key: String, _ arguments: String...) {
        phrase = Phrase(key, arguments: arguments)
    }
}
