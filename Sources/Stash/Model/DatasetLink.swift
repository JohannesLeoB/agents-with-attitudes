import Foundation

public struct DatasetLink: Codable, Equatable, Sendable {
    public var kind: String
    public var inlet: String
    public var space: String
    public var spaceName: String
    public var table: String
    public var tableName: String
    public var view: String?
    public var cadence: Int
    public var autoApply: Bool

    public static let cadences: [Int] = [0, 900, 3600, 21600]

    public init(kind: String, inlet: String, space: String, spaceName: String, table: String, tableName: String,
                view: String? = nil, cadence: Int = 0, autoApply: Bool = false) {
        self.kind = kind
        self.inlet = inlet
        self.space = space
        self.spaceName = spaceName
        self.table = table
        self.tableName = tableName
        self.view = view
        self.cadence = cadence
        self.autoApply = autoApply
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        kind = try values.decode(String.self, forKey: .kind)
        inlet = try values.decodeIfPresent(String.self, forKey: .inlet) ?? ""
        space = try values.decode(String.self, forKey: .space)
        spaceName = try values.decodeIfPresent(String.self, forKey: .spaceName) ?? ""
        table = try values.decode(String.self, forKey: .table)
        tableName = try values.decodeIfPresent(String.self, forKey: .tableName) ?? ""
        view = try values.decodeIfPresent(String.self, forKey: .view)
        cadence = try values.decodeIfPresent(Int.self, forKey: .cadence) ?? 0
        autoApply = try values.decodeIfPresent(Bool.self, forKey: .autoApply) ?? false
    }

    public var source: String { kind + "/" + space + "/" + table }

    public var kindTitle: String { kind.prefix(1).uppercased() + kind.dropFirst() }

    public var title: String {
        let names = [spaceName, tableName].filter { !$0.isEmpty }.joined(separator: " \u{203A} ")
        return names.isEmpty ? kindTitle : kindTitle + " \u{00B7} " + names
    }
}
