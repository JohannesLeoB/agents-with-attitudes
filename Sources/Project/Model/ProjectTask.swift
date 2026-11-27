import Foundation

public struct ProjectTask: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public var status: String
    public let due: Date?
    public let url: URL?
    public let milestone: Bool

    public init(id: String, name: String, status: String, due: Date?, url: URL?, milestone: Bool) {
        self.id = id
        self.name = name
        self.status = status
        self.due = due
        self.url = url
        self.milestone = milestone
    }
}

public struct TaskListChoice: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let place: String

    public init(id: String, name: String, place: String) {
        self.id = id
        self.name = name
        self.place = place
    }
}
