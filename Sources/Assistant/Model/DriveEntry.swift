import Foundation

public struct DriveEntry: Sendable, Equatable {
    public let id: String
    public let name: String
    public let mimeType: String
    public let isFolder: Bool
    public let kind: String
    public let modifiedAt: Date?
    public let webViewLink: String?

    public init(id: String, name: String, mimeType: String = "", isFolder: Bool = false, kind: String = "",
                modifiedAt: Date? = nil, webViewLink: String? = nil) {
        self.id = id
        self.name = name
        self.mimeType = mimeType
        self.isFolder = isFolder
        self.kind = kind
        self.modifiedAt = modifiedAt
        self.webViewLink = webViewLink
    }
}
