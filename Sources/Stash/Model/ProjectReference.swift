import Foundation

public struct ProjectReference: Identifiable, Hashable, Sendable {
    public let id: String
    public let number: String
    public let title: String

    public init(id: String, number: String, title: String) {
        self.id = id
        self.number = number
        self.title = title
    }

    public var label: String { number.isEmpty ? title : number + " \u{00B7} " + title }
}
