import Foundation

public struct FolderScheme: Codable, Equatable, Sendable {
    public var rootPattern: String
    public var folders: [SchemeFolder]
    public var roles: [String: String]

    public init(rootPattern: String, folders: [SchemeFolder], roles: [String: String]) {
        self.rootPattern = rootPattern
        self.folders = folders
        self.roles = roles
    }

    public static let empty = FolderScheme(rootPattern: "", folders: [], roles: [:])

    public func path(for role: ProjectRole) -> String? {
        roles[role.rawValue].flatMap { $0.isEmpty ? nil : $0 }
    }
}

public struct SchemeFolder: Codable, Equatable, Sendable, Identifiable {
    public var id: String
    public var name: String
    public var children: [SchemeFolder]

    public init(id: String = UUID().uuidString, name: String, children: [SchemeFolder] = []) {
        self.id = id
        self.name = name
        self.children = children
    }
}
