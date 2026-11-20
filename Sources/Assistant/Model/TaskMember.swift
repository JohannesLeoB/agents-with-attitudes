import Foundation

public struct TaskMember: Sendable, Equatable {
    public let id: String
    let username: String

    public init(id: String, username: String) {
        self.id = id
        self.username = username
    }
}
