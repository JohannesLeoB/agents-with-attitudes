import Foundation

public struct FolderContribution: Sendable, Equatable {
    public let inlet: String
    public let root: ProjectNode
    public let missing: [String]
    public let roles: [ProjectRole: String]

    public init(inlet: String, root: ProjectNode, missing: [String], roles: [ProjectRole: String]) {
        self.inlet = inlet
        self.root = root
        self.missing = missing
        self.roles = roles
    }
}
