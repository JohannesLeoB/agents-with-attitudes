import Foundation

public struct DriveLink: Codable, Sendable, Equatable, Identifiable {
    public let id: String
    var name: String
    var mimeType: String
    var webViewLink: String?
    var subtitle: Phrase?

    init(id: String, name: String, mimeType: String, webViewLink: String? = nil, subtitle: Phrase? = nil) {
        self.id = id
        self.name = name
        self.mimeType = mimeType
        self.webViewLink = webViewLink
        self.subtitle = subtitle
    }
}
