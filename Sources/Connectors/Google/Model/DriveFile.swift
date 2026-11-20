import Foundation

struct DriveFile: Identifiable, Equatable, Sendable {
    static let folderMime = "application/vnd.google-apps.folder"
    static let nativePrefix = "application/vnd.google-apps."

    var id: String
    var name: String
    var mimeType: String
    var modifiedAt: Date?
    var webViewLink: String?
    var size: Int?

    var isFolder: Bool { mimeType == Self.folderMime }

    var isNative: Bool { mimeType.hasPrefix(Self.nativePrefix) }

    var kind: String {
        switch mimeType {
        case Self.folderMime: "folder"
        case "application/pdf": "pdf"
        case "application/vnd.google-apps.spreadsheet": "sheet"
        case "application/vnd.google-apps.document": "document"
        case "application/vnd.google-apps.presentation": "presentation"
        default:
            if mimeType.hasPrefix("image/") { "image" }
            else if let subtype = mimeType.split(separator: "/").last, !subtype.isEmpty { subtype.lowercased() }
            else { "file" }
        }
    }
}
