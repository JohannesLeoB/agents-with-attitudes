import Foundation

public struct FolderContribution: Sendable, Equatable {
    public let connector: String
    public let root: ProjectNode
    public let missing: [String]
    public let roles: [ProjectRole: String]

    public init(connector: String, root: ProjectNode, missing: [String], roles: [ProjectRole: String]) {
        self.connector = connector
        self.root = root
        self.missing = missing
        self.roles = roles
    }
}
