import Foundation

public struct ProjectLink: Codable, Hashable, Sendable {
    public var service: String
    public var kind: String
    public var id: String
    public var name: String
    public var origin: String
    public var chosen: String

    public init(service: String, kind: String, id: String, name: String, origin: String, chosen: String) {
        self.service = service
        self.kind = kind
        self.id = id
        self.name = name
        self.origin = origin
        self.chosen = chosen
    }

    public static let tasks = "tasks"
    public static let time = "time"
}
