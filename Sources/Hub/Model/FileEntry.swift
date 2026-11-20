import Foundation

public struct FileEntry: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let mimeType: String
    public let isFolder: Bool
    public let size: Int?

    public init(id: String, name: String, mimeType: String, isFolder: Bool = false, size: Int? = nil) {
        self.id = id
        self.name = name
        self.mimeType = mimeType
        self.isFolder = isFolder
        self.size = size
    }
}

public struct FileFolder: Identifiable, Hashable, Sendable {
    public static let ownDrive = "root"

    public let id: String
    public let name: String

    public init(id: String, name: String) {
        self.id = id
        self.name = name
    }
}

public struct ProjectFolder: SyncRecord, Equatable {
    public var id: String
    public var connector: Connector.ID
    public var folder: FileFolder

    init(connector: Connector.ID, folder: FileFolder) {
        self.id = connector + "/" + folder.id
        self.connector = connector
        self.folder = folder
    }
}
