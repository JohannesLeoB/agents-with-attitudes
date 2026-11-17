import Foundation

public struct MediaFolderLine: Identifiable, Equatable, Sendable {
    public let path: String
    public let name: String
    public let level: Int
    public let count: Int
    public let parent: String?
    public let hasChildren: Bool

    public init(path: String, name: String, level: Int, count: Int, parent: String?, hasChildren: Bool) {
        self.path = path
        self.name = name
        self.level = level
        self.count = count
        self.parent = parent
        self.hasChildren = hasChildren
    }

    public var id: String { path }
}
