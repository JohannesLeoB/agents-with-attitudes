import Foundation

public struct Attachment: Codable, Sendable, Equatable, Identifiable {
    public var filename: String
    public var mimeType: String
    public var data: Data

    public var id: String { "\(filename)-\(data.count)" }

    public init(filename: String, mimeType: String, data: Data) {
        self.filename = filename
        self.mimeType = mimeType
        self.data = data
    }
}
