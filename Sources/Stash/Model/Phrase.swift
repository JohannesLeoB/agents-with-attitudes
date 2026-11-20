import Core
import Foundation

public struct Phrase: Equatable, Sendable {
    public let key: String
    public let arguments: [String]
    public let parts: [Phrase]
    public let separator: String

    public init(_ key: String, _ arguments: String...) {
        self.init(key, arguments: arguments)
    }

    public init(_ key: String, arguments: [String]) {
        self.key = key
        self.arguments = arguments
        parts = []
        separator = ""
    }

    private init(parts: [Phrase], separator: String) {
        key = ""
        arguments = []
        self.parts = parts
        self.separator = separator
    }

    public static func plain(_ text: String) -> Phrase { Phrase("stash.plain", text) }

    public static func joined(_ parts: [Phrase], separator: String = ", ") -> Phrase { Phrase(parts: parts, separator: separator) }

    public init(_ error: any Error) {
        switch error {
        case let failure as StashError: self = failure.phrase
        case let failure as ZipArchive.Failure: self = Phrase(failure.key)
        case let failure as SourceFailure: self = Phrase(failure.key, arguments: failure.arguments)
        default: self = .plain(error.localizedDescription)
        }
    }
}
