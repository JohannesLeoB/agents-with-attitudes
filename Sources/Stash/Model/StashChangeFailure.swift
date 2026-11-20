import Foundation

public struct StashChangeFailure: Error, Sendable, Equatable {
    public let phrase: Phrase
}
