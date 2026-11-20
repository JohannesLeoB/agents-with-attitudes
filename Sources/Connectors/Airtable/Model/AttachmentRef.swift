import Foundation

public struct AttachmentRef: Equatable, Sendable, Decodable {
    public let id: String
    public let url: URL
    public let filename: String
    public let type: String
    public let size: Int

    public init(id: String, url: URL, filename: String, type: String = "", size: Int = 0) {
        self.id = id
        self.url = url
        self.filename = filename
        self.type = type
        self.size = size
    }

    private enum CodingKeys: String, CodingKey {
        case id, url, filename, type, size
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        url = try container.decode(URL.self, forKey: .url)
        filename = try container.decode(String.self, forKey: .filename)
        type = try container.decodeIfPresent(String.self, forKey: .type) ?? ""
        size = try container.decodeIfPresent(Int.self, forKey: .size) ?? 0
    }
}
