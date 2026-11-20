import Core
import Foundation

public struct Person: Identifiable, Equatable, Codable, Sendable {
    public typealias ID = String
    public var id: ID
    var name: String

    public init(id: ID, name: String) {
        self.id = id
        self.name = name
    }
}
