import Foundation

public struct DraftWork: Identifiable, Hashable, Sendable {
    public let id: String
    public let modified: Date?
    public let letters: [String]

    public init(id: String, modified: Date?, letters: [String]) {
        self.id = id
        self.modified = modified
        self.letters = letters
    }

    public var name: String { id }
}
