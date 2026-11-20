import Foundation

public struct TableSchema: Equatable, Sendable, Decodable {
    public let id: String
    public let name: String
    public let primaryField: String
    public let fields: [FieldSchema]
    public let views: [ViewSchema]

    public init(id: String, name: String, primaryField: String, fields: [FieldSchema], views: [ViewSchema]) {
        self.id = id
        self.name = name
        self.primaryField = primaryField
        self.fields = fields
        self.views = views
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, fields, views
        case primaryField = "primaryFieldId"
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        primaryField = try container.decodeIfPresent(String.self, forKey: .primaryField) ?? ""
        fields = try container.decodeIfPresent([FieldSchema].self, forKey: .fields) ?? []
        views = try container.decodeIfPresent([ViewSchema].self, forKey: .views) ?? []
    }
}
