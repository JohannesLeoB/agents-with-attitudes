import Foundation

public struct AirtableSpace: Equatable, Sendable, Decodable {
    public let id: String
    public let name: String
    public let permission: String

    public init(id: String, name: String, permission: String) {
        self.id = id
        self.name = name
        self.permission = permission
    }

    private enum CodingKeys: String, CodingKey {
        case id, name
        case permission = "permissionLevel"
    }
}

public struct ViewSchema: Equatable, Sendable, Decodable {
    public let id: String
    public let name: String
    public let type: String

    public init(id: String, name: String, type: String) {
        self.id = id
        self.name = name
        self.type = type
    }
}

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

public struct TableRow: Equatable, Sendable {
    public let id: String
    public let created: Date?
    public let cells: [String: Cell]

    public init(id: String, created: Date? = nil, cells: [String: Cell]) {
        self.id = id
        self.created = created
        self.cells = cells
    }
}
