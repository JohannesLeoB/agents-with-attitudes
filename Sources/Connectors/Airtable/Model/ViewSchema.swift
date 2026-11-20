import Foundation

public struct ViewSchema: Equatable, Sendable, Decodable {
    public let id: String
    public let name: String
    public let type: String

    public init(id: String, name: String, type: String) {
        self.id = id
        self.name = name
        self.type = type
    }
}
