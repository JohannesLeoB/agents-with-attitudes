import Foundation

public struct DatasetFile: Codable, Equatable, Sendable {
    public static let name = "datensatz.json"
    public static let current = 1
    public static let loose = 0

    public var format: Int
    public var id: String
    public var area: String
    public var title: String
    public var tables: [String: [[String: String]]]

    public init(format: Int = Self.current, id: String, area: String, title: String, tables: [String: [[String: String]]]) {
        self.format = format
        self.id = id
        self.area = area
        self.title = title
        self.tables = tables
    }

    public enum CodingKeys: String, CodingKey {
        case format, id, area, tables
        case title = "name"
    }

    public var isLoose: Bool { format == Self.loose }

    public var rows: Int { tables.values.reduce(0) { $0 + $1.count } }

    public func rows(of table: DatasetTable) -> [[String: String]] { tables[table.rawValue] ?? [] }

    public func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(self)
    }
}
