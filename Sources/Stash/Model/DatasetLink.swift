import Chrome
import Core
import Foundation

public struct DatasetLink: Codable, Equatable, Sendable {
    public var kind: String
    public var connector: String
    public var space: String
    public var spaceName: String
    public var table: String
    public var tableName: String
    public var view: String?
    public var cadence: Cadence
    public var autoApply: Bool

    public static let choices: [CadenceChoice] = [.manual, .minutes15, .hour1, .hours6]

    public init(kind: String, connector: String, space: String, spaceName: String, table: String, tableName: String,
                view: String? = nil, cadence: Cadence = .manual, autoApply: Bool = false) {
        self.kind = kind
        self.connector = connector
        self.space = space
        self.spaceName = spaceName
        self.table = table
        self.tableName = tableName
        self.view = view
        self.cadence = cadence
        self.autoApply = autoApply
    }

    public enum CodingKeys: String, CodingKey {
        case kind, space, spaceName, table, tableName, view, cadence, autoApply
        case connector = "inlet"
    }

    public init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        kind = try fields.decode(String.self, forKey: .kind)
        connector = try fields.decode(String.self, forKey: .connector)
        space = try fields.decode(String.self, forKey: .space)
        spaceName = try fields.decode(String.self, forKey: .spaceName)
        table = try fields.decode(String.self, forKey: .table)
        tableName = try fields.decode(String.self, forKey: .tableName)
        view = try fields.decodeIfPresent(String.self, forKey: .view)
        let seconds = try fields.decode(Int.self, forKey: .cadence)
        cadence = seconds > 0 ? .every(.seconds(seconds)) : .manual
        autoApply = try fields.decode(Bool.self, forKey: .autoApply)
    }

    public func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(kind, forKey: .kind)
        try fields.encode(connector, forKey: .connector)
        try fields.encode(space, forKey: .space)
        try fields.encode(spaceName, forKey: .spaceName)
        try fields.encode(table, forKey: .table)
        try fields.encode(tableName, forKey: .tableName)
        try fields.encodeIfPresent(view, forKey: .view)
        let seconds = if case .every(let interval) = cadence { Int(interval.components.seconds) } else { 0 }
        try fields.encode(seconds, forKey: .cadence)
        try fields.encode(autoApply, forKey: .autoApply)
    }

    public var source: String { kind + "/" + space + "/" + table }

    public func kindTitle(_ appearance: Appearance) -> String {
        kind == FolderSourceStore.kind ? appearance.string("stash.source.folder") : kindName
    }

    public var kindName: String { kind.prefix(1).uppercased() + kind.dropFirst() }

    public func title(_ appearance: Appearance) -> String {
        let names = [spaceName, tableName].filter { !$0.isEmpty }.joined(separator: " \u{203A} ")
        return names.isEmpty ? kindTitle(appearance) : kindTitle(appearance) + " \u{00B7} " + names
    }
}
