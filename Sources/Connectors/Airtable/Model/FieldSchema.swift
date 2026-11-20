import Foundation

public struct FieldSchema: Equatable, Sendable, Decodable {
    public let id: String
    public let name: String
    public let type: String
    public let precision: Int?
    public let linkedTable: String?

    public init(id: String, name: String, type: String, precision: Int? = nil, linkedTable: String? = nil) {
        self.id = id
        self.name = name
        self.type = type
        self.precision = precision
        self.linkedTable = linkedTable
    }

    private struct Options: Decodable {
        let precision: Int?
        let linkedTableId: String?
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, type, options
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        type = try container.decode(String.self, forKey: .type)
        let options = try? container.decodeIfPresent(Options.self, forKey: .options)
        precision = options?.precision
        linkedTable = options?.linkedTableId
    }
}
