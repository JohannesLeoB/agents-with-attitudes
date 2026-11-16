import Foundation

public struct SourceTable: Identifiable, Equatable, Sendable {
    public let name: String
    public let columns: [String]
    public let rows: [[String: String]]

    public var id: String { name }

    public var isRelations: Bool { columns.contains("Pos_A") && columns.contains("Pos_B") }
}

public struct SourceInventory: Equatable, Sendable {
    public var name: String
    public var tables: [SourceTable] = []
    public var images: [URL] = []
    public var documents: [URL] = []
    public var skipped = 0
    public var unreadable: [String] = []
    public var duplicates: [String: String] = [:]
    public var kassette: PackProfile?

    public var main: SourceTable? { tables.filter { !$0.isRelations }.max { $0.rows.count < $1.rows.count } }
}

public struct SourceResult: Equatable, Sendable {
    public var entries = 0
    public var images = 0
    public var relations = 0
    public var extras: [String] = []
    public var skipped = 0
}
