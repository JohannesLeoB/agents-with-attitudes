import Foundation

public struct ProjectNode: Identifiable, Hashable, Sendable {
    public let url: URL
    public let path: String
    public let folder: Bool
    public let size: Int?
    public let modified: Date?
    public let cloud: Bool

    public init(url: URL, path: String, folder: Bool, size: Int?, modified: Date?, cloud: Bool) {
        self.url = url
        self.path = path
        self.folder = folder
        self.size = size
        self.modified = modified
        self.cloud = cloud
    }

    public var id: String { url.path }

    public var name: String { url.lastPathComponent }
}
