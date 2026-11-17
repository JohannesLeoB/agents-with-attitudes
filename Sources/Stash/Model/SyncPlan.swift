import Foundation

public struct FieldKey: Hashable, Sendable {
    public let position: Int
    public let column: String

    public init(position: Int, column: String) {
        self.position = position
        self.column = column
    }
}

public struct SyncChoices: Equatable, Sendable {
    public var keepLocal: Set<FieldKey>
    public var archiveGone: Bool
    public var revive: Bool

    public init(keepLocal: Set<FieldKey> = [], archiveGone: Bool = false, revive: Bool = true) {
        self.keepLocal = keepLocal
        self.archiveGone = archiveGone
        self.revive = revive
    }
}

public struct SyncSummary: Codable, Equatable, Sendable {
    public var added: Int
    public var changed: Int
    public var conflicts: Int
    public var gone: Int
    public var columns: Int
    public var back: Int
    public var unloaded: [String]

    static let named = 3

    public init(added: Int = 0, changed: Int = 0, conflicts: Int = 0, gone: Int = 0, columns: Int = 0, back: Int = 0,
                unloaded: [String] = []) {
        self.added = added
        self.changed = changed
        self.conflicts = conflicts
        self.gone = gone
        self.columns = columns
        self.back = back
        self.unloaded = unloaded
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        added = try values.decodeIfPresent(Int.self, forKey: .added) ?? 0
        changed = try values.decodeIfPresent(Int.self, forKey: .changed) ?? 0
        conflicts = try values.decodeIfPresent(Int.self, forKey: .conflicts) ?? 0
        gone = try values.decodeIfPresent(Int.self, forKey: .gone) ?? 0
        columns = try values.decodeIfPresent(Int.self, forKey: .columns) ?? 0
        back = try values.decodeIfPresent(Int.self, forKey: .back) ?? 0
        unloaded = try values.decodeIfPresent([String].self, forKey: .unloaded) ?? []
    }

    public var isEmpty: Bool { added == 0 && changed == 0 && conflicts == 0 && gone == 0 && columns == 0 && back == 0 }

    public var text: String {
        var parts: [String] = []
        if added > 0 { parts.append("\(added) neu") }
        if changed > 0 { parts.append("\(changed) geändert") }
        if conflicts > 0 { parts.append(conflicts == 1 ? "1 Konflikt" : "\(conflicts) Konflikte") }
        if gone > 0 { parts.append("\(gone) entfernt") }
        if back > 0 { parts.append("\(back) wieder da") }
        if columns > 0 { parts.append(columns == 1 ? "1 Spalte" : "\(columns) Spalten") }
        if parts.isEmpty { parts.append("keine Änderungen") }
        if let missing = Self.unloadedText(unloaded) { parts.append(missing) }
        return parts.joined(separator: ", ")
    }

    public static func unloadedText(_ names: [String]) -> String? {
        guard !names.isEmpty else { return nil }
        let shown = names.prefix(named).joined(separator: ", ") + (names.count > named ? " \u{2026}" : "")
        return (names.count == 1 ? "1 Anhang" : "\(names.count) Anhänge") + " nicht geladen: " + shown
    }
}

public struct SyncPlan: Equatable, Sendable {
    public struct AddedRow: Equatable, Sendable, Identifiable {
        public let key: String
        public let title: String
        public let row: [String: String]
        public var id: String { key }
    }

    public struct FieldChange: Equatable, Sendable, Identifiable {
        public let key: String
        public let position: Int
        public let name: String
        public let column: String
        public let local: String
        public let incoming: String
        public let conflict: Bool
        public var id: FieldKey { FieldKey(position: position, column: column) }
    }

    public struct GoneRow: Equatable, Sendable, Identifiable {
        public let position: Int
        public let name: String
        public let key: String
        public var id: Int { position }
    }

    public struct ColumnRename: Equatable, Sendable, Identifiable {
        public let from: String
        public let to: String
        public var id: String { from }
    }

    public var added: [AddedRow] = []
    public var changes: [FieldChange] = []
    public var gone: [GoneRow] = []
    public var back: [GoneRow] = []
    public var unchanged = 0
    public var skipped = 0
    public var renamed: [ColumnRename] = []
    public var newColumns: [String] = []
    public var missingColumns: [String] = []
    public var files: [SourceFile] = []
    public var unloaded: [String] = []
    public var fetched: Date
    public var complete: Bool
    public var rows: Int
    public var mapping: SourceMapping
    var incoming: [String: [String: String]] = [:]
    var columns: Set<String> = []

    public var conflicts: [FieldChange] { changes.filter(\.conflict) }

    public var isSafe: Bool { conflicts.isEmpty && gone.isEmpty && back.isEmpty && renamed.isEmpty && missingColumns.isEmpty }

    public var summary: SyncSummary {
        let conflicted = Set(conflicts.map(\.position))
        let changed = Set(changes.map(\.position)).subtracting(conflicted)
        return SyncSummary(added: added.count, changed: changed.count, conflicts: conflicts.count, gone: gone.count,
                           columns: renamed.count + newColumns.count + missingColumns.count, back: back.count, unloaded: unloaded)
    }

    func agrees(with other: SyncPlan) -> Bool {
        added == other.added && changes == other.changes && gone == other.gone && back == other.back
    }

    public var isEmpty: Bool { summary.isEmpty }
}
