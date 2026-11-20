import Foundation

public struct SourceTable: Identifiable, Equatable, Sendable {
    public static let previewRows = 5

    public let name: String
    public let columns: [String]
    public let rows: [[String: String]]
    public var keys: [String]
    public var columnKeys: [String: String]
    public var hints: [String: SourceRole]

    public init(name: String, columns: [String], rows: [[String: String]], keys: [String] = [],
                columnKeys: [String: String] = [:], hints: [String: SourceRole] = [:]) {
        self.name = name
        self.columns = columns
        self.rows = rows
        self.keys = keys
        self.columnKeys = columnKeys
        self.hints = hints
    }

    public var id: String { name }

    public func key(at index: Int) -> String { index < keys.count ? keys[index] : "" }

    public var isRelations: Bool { columns.contains("Pos_A") && columns.contains("Pos_B") }

    public var preview: ArraySlice<[String: String]> { rows.prefix(Self.previewRows) }
}

public struct SourceInventory: Equatable, Sendable {
    public var name: String
    public var tables: [SourceTable] = []
    public var images: [URL] = []
    public var documents: [URL] = []
    public var skipped = 0
    public var unreadable: [String] = []
    public var unloaded: [String] = []
    public var duplicates: [String: String] = [:]
    public var enclosedProfile: PackProfile?

    public init(name: String, tables: [SourceTable] = [], images: [URL] = [], documents: [URL] = []) {
        self.name = name
        self.tables = tables
        self.images = images
        self.documents = documents
    }

    public var main: SourceTable? { tables.filter { !$0.isRelations }.max { $0.rows.count < $1.rows.count } }
}

public struct SourceResult: Equatable, Sendable {
    public var entries = 0
    public var images = 0
    public var relations = 0
    public var extras: [String] = []
    public var skipped = 0
    public var positions: [Int] = []
    public var unstored: [String] = []
}
